extends Control

## The Runner 2's opening film (plan step 8, 2026-12-16): about 60 seconds, played by the engine with
## the game's own models: no video file. Seven shots: the Spiral, the Gates waking, the two blocs,
## Cradle Station, Marrow's crate in the Moth's hold, Kessel's collector, the Moth leaving (title).
## The words under the first six are the first six prologue cards (runner2_data.gd STORY.prologue),
## so after the film the game shows only the last card (what to do first).
## Shown once when a new captain starts (runner2_game.gd `_show_film`) and again from ⚙ Options
## ("Watch the opening": `replay`, runs over the paused game). Skip: the button, Esc, the Pad's B,
## Android back. Each shot is built when it starts, under the black of the fade.

signal done

const Space = preload("res://scripts/games/runner2/runner2_space.gd")
const Walk = preload("res://scripts/games/runner2/runner2_walk.gd")
const D = preload("res://scripts/games/runner2/runner2_data.gd")
const UI = preload("res://scripts/games/runner2/runner2_ui.gd")

const SHOTS := ["spiral", "gates", "blocs", "cradle", "hold", "collector", "title"]
const SHOT_SECS := 9.0
const TITLE_SECS := 6.0
const FADE := 0.7
const ACCENT := Color("4fc3ff")

var captain := ""                 # the captain's name ("%s" in the fourth card)
var hero_model := "Soldier_Male"
var replay := false

var _vp: SubViewport
var _root: Node3D = null          # the shot on screen
var _cam: Camera3D
var _p := {}                      # the shot's moving parts by name
var _i := -1
var _t := 0.0
var _ended := false
var _black: ColorRect
var _band: Control
var _head: Label
var _line: Label
var _big: Label
var _sub: Label

static func total_secs() -> float:
	return SHOT_SECS * (SHOTS.size() - 1) + TITLE_SECS

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if replay:
		process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vp = Space.viewport(self)
	var top := _bar(0.0, 0.07)
	top.name = "TopBar"
	add_child(top)
	_band = _bar(0.74, 1.0)
	add_child(_band)
	var box := UI.vbox(6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(box)
	box.anchor_left = 0.08
	box.anchor_right = 0.92
	box.anchor_top = 0.0
	box.anchor_bottom = 1.0
	box.offset_top = 10
	_head = UI.label("", 26, ACCENT)
	box.add_child(_head)
	_line = UI.label("", 21, Color("eaf6ff"), true)
	box.add_child(_line)
	_big = UI.label("", 76, Color("eaf6ff"))
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.add_theme_color_override("font_outline_color", Color("04101c"))
	_big.add_theme_constant_override("outline_size", 16)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_big)
	_big.anchor_left = 0.0
	_big.anchor_right = 1.0
	_big.anchor_top = 0.24
	_big.anchor_bottom = 0.24
	_sub = UI.label("", 30, Color("ffb547"))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sub)
	_sub.anchor_left = 0.0
	_sub.anchor_right = 1.0
	_sub.anchor_top = 0.42
	_sub.anchor_bottom = 0.42
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skip := UI.button(UI.tr_s("Skip") + "  ▶▶", finish, Color("5d6f82"), 20, 48)
	skip.name = "Skip"
	add_child(skip)
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -176
	skip.offset_right = -20
	skip.offset_top = 34
	skip.offset_bottom = 82
	_next()

func _bar(from: float, to: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0.74)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0
	r.anchor_right = 1.0
	r.anchor_top = from
	r.anchor_bottom = to
	return r

func _unhandled_input(event: InputEvent) -> void:
	var back := event.is_action_pressed("ui_cancel") or (InputMap.has_action("pad_b") and event.is_action_pressed("pad_b"))
	if back:
		get_viewport().set_input_as_handled()
		finish()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and replay:
		finish()

## The end, or Skip. Emits `done` once; the owner frees the film.
func finish() -> void:
	if _ended:
		return
	_ended = true
	set_process(false)
	done.emit()

func shot() -> String:
	return str(SHOTS[_i]) if _i >= 0 and _i < SHOTS.size() else ""

## For the screenshot tool: jump to shot `i`, `secs` in.
func jump(i: int, secs: float) -> void:
	_i = i - 1
	_next()
	_t = secs
	_process(0.0)

func _next() -> void:
	_i += 1
	if _i >= SHOTS.size():
		finish()
		return
	if _root != null:
		_vp.remove_child(_root)
		_root.queue_free()
	_root = Node3D.new()
	_vp.add_child(_root)
	_p = {}
	_t = 0.0
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 900.0
	_root.add_child(_cam)
	call("_build_" + shot())
	var last := _i == SHOTS.size() - 1
	_band.visible = not last
	_big.text = UI.tr_s("The Runner 2").to_upper() if last else ""
	_sub.text = UI.tr_s("The Keeper's Debt") if last else ""
	if not last:
		var card: Array = D.STORY.prologue[_i]
		_head.text = UI.tr_s(str(card[1]))
		var line := UI.tr_s(str(card[2]))
		_line.text = (line % captain) if line.contains("%s") else line
	_process(0.0)

func _process(dt: float) -> void:
	if _ended or _root == null:
		return
	_t += dt
	var dur := TITLE_SECS if _i == SHOTS.size() - 1 else SHOT_SECS
	var a := maxf(1.0 - _t / FADE, (_t - (dur - FADE)) / FADE)
	_black.color.a = clampf(a, 0.0, 1.0)
	if _i == SHOTS.size() - 1:
		var show := clampf((_t - 0.9) / 1.2, 0.0, 1.0)
		_big.modulate.a = show
		_sub.modulate.a = clampf((_t - 1.8) / 1.2, 0.0, 1.0)
	call("_run_" + shot(), _t, _t / dur)
	if _t >= dur:
		_next()

# ================================================================ shot kit

func _space(sector: String, sun_deg: Vector3, energy: float = 1.6) -> void:
	_root.add_child(Space.environment(sector))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = sun_deg
	sun.light_energy = energy
	sun.light_color = Space.MOODS[sector].light
	_root.add_child(sun)
	_p.dust = Space.dust(80)
	_root.add_child(_p.dust)

## A dark room (the Moth's hold, the hangar): no sky, a little grey light, a metal floor.
func _room(tiles: int, ambient: Color) -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.012, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = not Space._old_adreno()
	env.glow_hdr_threshold = 1.1
	env.glow_intensity = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.02, 0.04, 0.07)
	env.fog_density = 0.035
	we.environment = env
	_root.add_child(we)
	var half := (tiles - 1) / 2.0
	for x in tiles:
		for z in tiles:
			var tile := Walk.fit("Platform_Metal" if (x + z) % 2 == 0 else "Platform_DarkPlates", Walk.CELL, false, true)
			tile.position = Vector3((x - half) * Walk.CELL, 0, (z - half) * Walk.CELL)
			_root.add_child(tile)

func _lamp(at: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	_root.add_child(l)
	return l

func _prop(model: String, size: float, at: Vector3, yaw: float = 0.0, tall: bool = false) -> Node3D:
	var n := Walk.fit(model, size, tall)
	n.position = at
	n.rotation.y = yaw
	_root.add_child(n)
	return n

func _person(model: String, at: Vector3, yaw: float) -> Node3D:
	var n: Node3D = Walk.person(model)[0]
	n.position = at
	n.rotation.y = yaw
	_root.add_child(n)
	return n

func _ship(model: String, length: float, at: Vector3, yaw: float, look: Array = [0.0, 1.0, 1.0], burn: float = 0.0) -> Node3D:
	var s := Space.ship(model, length, look)
	s.position = at
	s.rotation.y = yaw
	_root.add_child(s)
	if burn > 0.0:
		var f := Space.flame(length * 0.045)
		f.position = Vector3(0, 0, length * 0.5)
		f.scale.z = burn
		s.add_child(f)
	return s

func _look(from: Vector3, at: Vector3) -> void:
	_cam.position = from
	_cam.look_at(at)
	if _p.has("dust"):
		Space.update_dust(_p.dust, from, Vector3(0, 0, 6.0))

# ================================================================ the shots

## 1 The Spiral: the black hole at its heart, worlds strung along it.
func _build_spiral() -> void:
	_space("hollow_deep", Vector3(-30, 40, 0), 1.3)
	var hole := Space.black_hole(11.0, Color(1.0, 0.62, 0.30))
	hole.position = Vector3(0, 0, -150)
	_root.add_child(hole)
	_p.hole = hole
	var looks := ["earth", "world_rocky", "moon", "port_moon", "earth"]
	for i in looks.size():
		var a := 0.5 + i * 0.62
		var pl := Space.planet(looks[i], 3.0 + (i % 3) * 1.6, 2.0 + i * 3.1)
		pl.position = Vector3(cos(a) * (34.0 + i * 13.0), -4.0 + i * 2.2, -150.0 + sin(a) * (30.0 + i * 16.0) + 46.0)
		_root.add_child(pl)

func _run_spiral(t: float, _f: float) -> void:
	(_p.hole as Node3D).rotation.y = t * 0.05
	_look(Vector3(-26.0 + t * 1.4, 13.0 - t * 0.5, 24.0 - t * 2.6), Vector3(0, 0, -150))

## 2 The Gates wake, and nine species pour through.
func _build_gates() -> void:
	_space("veil_expanse", Vector3(-20, -150, 0), 1.5)
	_p.gate = Space.gate(9.0)
	_root.add_child(_p.gate)
	_p.glow = _lamp(Vector3(0, 0, 0), Color(0.70, 0.45, 1.0), 0.0, 60.0)
	var fleet := []
	var fams := ["blue", "green", "black", "red", "ufo", "blue", "black", "green", "red"]
	for i in fams.size():
		var list: Array = Space.ENEMY_MODELS[fams[i]]
		var s := _ship(str(list[i % list.size()]), 4.0 + (i % 3) * 1.1, Vector3.ZERO, PI, Space.ENEMY_LOOK[fams[i]], 1.4)
		fleet.append([s, Vector3(sin(i * 2.4) * 4.6, cos(i * 1.7) * 3.6, 0.0), -74.0 - i * 13.0])
	_p.fleet = fleet

func _run_gates(t: float, f: float) -> void:
	((_p.gate as Node3D).get_node("Spin") as Node3D).rotation.z = t * 0.5
	(_p.glow as OmniLight3D).light_energy = 5.0 * clampf(t / 3.0, 0.0, 1.0)
	for it in _p.fleet:
		# out of the dark behind the ring, through it and past the camera (nose towards +Z)
		(it[0] as Node3D).position = (it[1] as Vector3) + Vector3(0, 0, float(it[2]) + t * 19.0)
		(it[0] as Node3D).visible = (it[0] as Node3D).position.z > -6.0 or t > 2.4
	_look(Vector3(15.0 - f * 5.0, 5.0, 31.0 - f * 6.0), Vector3(0, 0.5, 0))

## 3 Two blocs face each other; the Sskarn wait between them.
func _build_blocs() -> void:
	_space("ember_drift", Vector3(-35, 10, 0), 1.7)
	var ships := []
	for i in 5:
		var z := -8.0 - i * 9.0
		ships.append(_ship(["Challenger", "Dispatcher", "Spaceship2"][i % 3], 6.5 + (i % 2) * 2.0,
			Vector3(-9.0 - (i % 2) * 3.5, (i % 3) * 2.2 - 2.0, z), -PI / 2.0, Space.ENEMY_LOOK.blue))
		ships.append(_ship(["Omen", "Executioner", "Spaceship3"][i % 3], 6.5 + ((i + 1) % 2) * 2.0,
			Vector3(9.0 + (i % 2) * 3.5, ((i + 1) % 3) * 2.2 - 2.0, z), PI / 2.0, Space.ENEMY_LOOK.black if i % 2 == 0 else Space.ENEMY_LOOK.red))
	_p.ships = ships
	_p.hunt = [_ship("Zenith", 3.0, Vector3(-1.6, -1.0, -44.0), 0.0, Space.ENEMY_LOOK.ufo, 0.8),
		_ship("Zenith", 3.0, Vector3(2.2, 0.6, -50.0), 0.0, Space.ENEMY_LOOK.ufo, 0.8)]
	_lamp(Vector3(-12, 6, -20), Color(0.35, 0.65, 1.0), 3.0, 40.0)
	_lamp(Vector3(12, 6, -20), Color(1.0, 0.35, 0.25), 3.0, 40.0)

func _run_blocs(t: float, _f: float) -> void:
	for i in (_p.ships as Array).size():
		((_p.ships as Array)[i] as Node3D).rotation.z = 0.05 * sin(t * 0.6 + i)
	for i in (_p.hunt as Array).size():
		((_p.hunt as Array)[i] as Node3D).position.y = -1.0 + i * 1.6 + 0.5 * sin(t * 0.8 + i * 2.0)
	_look(Vector3(0.0, 2.5 + t * 0.12, 14.0 - t * 1.7), Vector3(0, 0, -46))

## 4 Cradle Station over the home world.
func _build_cradle() -> void:
	_space("cradle_reach", Vector3(-24, -130, 0), 1.7)
	var world := Space.planet("earth", 46.0, 3.0)
	world.position = Vector3(62, -22, -120)
	_root.add_child(world)
	_p.world = world
	var moon := Space.planet("moon", 7.0, 9.0)
	moon.position = Vector3(-58, 20, -150)
	_root.add_child(moon)
	_p.station = Space.station(9.0, ACCENT)
	(_p.station as Node3D).rotation_degrees = Vector3(18, 0, 10)
	_root.add_child(_p.station)
	_p.traffic = [_ship("Dispatcher", 2.6, Vector3.ZERO, -PI / 2.0, Space.ENEMY_LOOK.blue, 1.0),
		_ship("Spaceship2", 2.2, Vector3.ZERO, PI / 2.0, Space.ENEMY_LOOK.green, 1.0)]

func _run_cradle(t: float, _f: float) -> void:
	(_p.station as Node3D).rotate_object_local(Vector3.UP, 0.0025)
	(_p.world as Node3D).rotation.y = t * 0.012
	((_p.traffic as Array)[0] as Node3D).position = Vector3(-40.0 + t * 6.0, 7.0, -14.0)
	((_p.traffic as Array)[1] as Node3D).position = Vector3(36.0 - t * 5.0, -6.0, 9.0)
	var a := 0.5 + t * 0.03
	_look(Vector3(-sin(a) * 34.0, 6.0 + t * 0.3, cos(a) * 34.0), Vector3(4, 0, 0))

## 5 The Moth's hold: the crate Marrow never let you touch. It hums.
func _build_hold() -> void:
	_room(5, Color(0.30, 0.38, 0.5))
	_prop("Ess_Prop_Crate_Large", 1.7, Vector3(0, 0, -1.2), 0.3)
	_p.hum = _lamp(Vector3(0, 1.5, -1.2), Color(0.30, 0.85, 1.0), 2.0, 9.0)
	_prop("Ess_Prop_Crate", 1.1, Vector3(-3.4, 0, -2.6), 0.5)
	_prop("Ess_Prop_Crate_Tarp", 1.4, Vector3(3.6, 0, -3.0), -0.4)
	_prop("Ess_Prop_Barrel1", 0.8, Vector3(-4.6, 0, 0.6))
	_prop("Ess_Prop_Shelves_WideTall", 2.6, Vector3(0, 0, -6.4))
	_prop("Ess_Prop_Shelves_WideShort", 2.4, Vector3(-4.4, 0, -6.2))
	_prop("Ess_Prop_Locker", 2.0, Vector3(4.6, 0, -6.2), 0.0, true)
	_prop("Cat", 0.55, Vector3(2.2, 0, 0.9), -2.2)
	_person(hero_model, Vector3(-1.7, 0, 1.5), PI - 0.5)
	_lamp(Vector3(-3, 3.4, 4), Color(1.0, 0.8, 0.6), 1.2, 12.0)

func _run_hold(t: float, _f: float) -> void:
	(_p.hum as OmniLight3D).light_energy = 2.4 + 1.6 * sin(t * 5.0) + 0.5 * sin(t * 31.0)
	_look(Vector3(3.2 - t * 0.14, 2.7 - t * 0.06, 7.4 - t * 0.24), Vector3(-0.4, 0.9, -1.0))

## 6 Kessel's collector in the hangar, the Moth behind her.
func _build_collector() -> void:
	_room(7, Color(0.42, 0.30, 0.28))
	_ship("Spaceship", 9.0, Vector3(1.5, 2.1, -9.0), 0.9, [0.30, 0.8, 0.95])
	_person("Suit_Female", Vector3(0, 0, -1.0), 0.0)
	_person("Casual2_Male", Vector3(-1.8, 0, -2.2), 0.25)
	_person("Worker_Male", Vector3(1.9, 0, -2.4), -0.25)
	_person(hero_model, Vector3(-2.0, 0, 2.4), PI - 0.45)
	_prop("Ess_Prop_Crate_Large", 1.6, Vector3(-5.0, 0, -4.0), 0.4)
	_prop("Ess_Prop_Barrel1", 0.8, Vector3(5.2, 0, -1.0))
	_lamp(Vector3(0, 3.2, 0.4), Color(1.0, 0.42, 0.30), 3.2, 11.0)
	_lamp(Vector3(2, 5, -9), Color(0.5, 0.75, 1.0), 2.6, 16.0)

func _run_collector(t: float, _f: float) -> void:
	_look(Vector3(3.0 - t * 0.2, 2.1, 6.6 - t * 0.12), Vector3(-0.3, 1.3, -1.0))

## 7 The Moth leaves Cradle Station: the title.
func _build_title() -> void:
	_space("cradle_reach", Vector3(-24, -130, 0), 1.7)
	var world := Space.planet("earth", 46.0, 3.0)
	world.position = Vector3(70, -26, -110)
	_root.add_child(world)
	var st := Space.station(8.0, ACCENT)
	st.position = Vector3(-16, 3, 22)
	st.rotation_degrees = Vector3(18, 0, 10)
	_root.add_child(st)
	_p.moth = _ship("Spaceship", 4.2, Vector3.ZERO, 0.0, [0.30, 0.8, 0.95], 1.8)
	_lamp(Vector3(-4, 3, 4), ACCENT, 2.4, 16.0)

func _run_title(t: float, _f: float) -> void:
	var m := _p.moth as Node3D
	m.position = Vector3(1.6, -2.6 + 0.15 * sin(t * 0.9), -t * 3.0)
	m.rotation.z = 0.12 * sin(t * 0.5)
	_look(m.position + Vector3(-4.6, 2.6, 8.5 + t * 1.2), m.position + Vector3(-1.0, 2.6, -6.0))

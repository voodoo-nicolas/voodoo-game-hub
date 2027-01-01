extends Control

const IntroFilm = preload("res://scripts/games/geometry_wars/intro_film.gd")

## Neon Blast (internal id geometry_wars; the name is a placeholder, set in
## geometry_wars_help.gd TITLE + manifest.json): a dual-stick neon voodoo
## shooter. Your ship is a horned skull firing a storm of pins. The classic
## modes (Endless, Time Attack, Unarmed, Sanctuary, Stampede, Coffin, Boss
## Rush) and the Campaign (72 levels in 8 worlds since 2026-12-19, was 40 in 6, bosses, familiars, Cursed
## runs) all run on one rule set per game (geometry_wars_levels.gd).
##
## Files: _core (enemies, bullets, collisions), _bosses, _drones, _levels
## (modes + campaign data), _sounds (effects + the adaptive music, played
## by the hub's Music library), _campaign (the level map), arena_canvas
## (drawing + the springy grid).
##
## The maps are bigger than the screen: the view shows 19 grid squares top
## to bottom and a camera follows the ship (a minimap showed the rest until 2026-12-14; hidden now).

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const Ui = preload("res://scripts/common/ui.gd")
const Core = preload("res://scripts/games/geometry_wars/geometry_wars_core.gd")
const Bosses = preload("res://scripts/games/geometry_wars/geometry_wars_bosses.gd")
const Drones = preload("res://scripts/games/geometry_wars/geometry_wars_drones.gd")
const Ship = preload("res://scripts/games/geometry_wars/geometry_wars_ship.gd")
const ShipUp = preload("res://scripts/games/geometry_wars/geometry_wars_ship_up.gd")
const Levels = preload("res://scripts/games/geometry_wars/geometry_wars_levels.gd")
const Sounds = preload("res://scripts/games/geometry_wars/geometry_wars_sounds.gd")
const Campaign = preload("res://scripts/games/geometry_wars/geometry_wars_campaign.gd")
## Shared recorded sounds (media/common/sfx/, docs/claude/sfx-library.md): real
## explosions layered under the synth bomb, death and boss kill (audit
## 2026-12-12). The synth kit (_sounds.gd) still plays everything else.
const SoundLib = preload("res://scripts/games/geometry_wars/sound_lib.gd")
## Landing menu style: S8 Diagonal Split (docs/MENU_STYLES.md). Unused since 2026-12-14 (carousel below); kept.
const MenuStyles = preload("res://scripts/games/geometry_wars/menu_styles.gd")
## Menus on the carousel standard (2026-12-14, owner: "sleek, lean, and easy to understand"):
## geometry_wars_carousel.gd, games/geometry_wars/MENU_MAP.md.
const Carousel = preload("res://scripts/games/geometry_wars/geometry_wars_carousel.gd")
const HomeKit = preload("res://scripts/games/geometry_wars/home_kit.gd")
const ArenaCanvas = preload("res://scripts/games/geometry_wars/arena_canvas.gd")
## Look pass 2026-11-25: space backdrop, vignette, flashes, UI pops.
const Fx = preload("res://scripts/games/geometry_wars/geometry_wars_fx.gd")
const JoystickCanvas = preload("res://scripts/games/geometry_wars/joystick_canvas.gd")
## The app's shared on-screen controller (scripts/common/pad/, docs/claude/pad.md): two floating sticks
## (left moves, right aims and fires) and a Bomb button between them. Older apps don't have it and keep
## the floating sticks and the Bomb bar below, exactly as before.
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const PAD_LAYOUTS_PATH := "res://scripts/common/pad/pad_layouts.gd"
const HELP = preload("res://scripts/games/geometry_wars/geometry_wars_help.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SAVE_PATH := "user://geometry_wars_save.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [NEW 2026-11-24] STANDARDS §18; APK-side, load() guarded
var cloud: Node = null

const SHOCKWAVE_TIME := 0.8
## Hit circles, in grid squares (Core.U pixels each).
const PLAYER_RADIUS := 0.35
const BULLET_RADIUS := 0.2
## A burst of three shots, ten bursts a second = 30 rounds a second. The
## middle shot is faster and flies farther than the two beside it.
const FIRE_INTERVAL := 0.1
const BULLET_SPEED := 22.0
const MID_BULLET_SPEED := 27.0
const BULLET_LIFE := 0.6
const MID_BULLET_LIFE := 1.0
const MAX_ENEMIES := 90
## Bosses stop sending minions while this many enemies are out.
const BOSS_MINION_CAP := 40
## Most bombs / lives you can hold (owner 2026-10-06: 9 bombs and 17 lives
## came far too quickly).
const MAX_BOMBS := 5
const MAX_LIVES := 5
## Each extra bomb / life costs more points than the last: the gap after
## the k-th one is bomb_every (life_every) x (1 + EXTRA_GROWTH x k) /
## EXTRA_EASE (owner, 2026-10-07: earned too rarely now -- 50% easier).
const EXTRA_GROWTH := 0.5
const EXTRA_EASE := 1.5
## Audit 2026-12-12: scores climb with the multiplier (x1000+ late on), so a
## gap that only grows linearly handed out ~120 lives in a 10-minute Endless
## run (a bot never ran out). From the (EXTRA_FLAT + 1)-th extra on, each gap
## is also EXTRA_LATE times the last; the first EXTRA_FLAT + 1 are unchanged.
const EXTRA_LATE := 1.6
const EXTRA_FLAT := 2
## The shield after (re)spawning: a halo for 5 s, and 6 quick beeps in the
## last 1.2 s warn that it is about to drop.
const INVULN_TIME := 5.0
const BEEP_WINDOW := 1.2
const BEEP_COUNT := 6
## After a death the ship is gone this long before it reappears.
const RESPAWN_TIME := 1.3
const JOYSTICK_RADIUS := 70.0
const JOYSTICK_DEADZONE := 0.15
const MAX_PARTICLES := 600
const MAX_CRYSTALS := 300
## The view is this many grid squares tall.
const VIEW_SQUARES := 19.0
const HUD_H := 76.0
## How thick the bomb bar is.
const BOMB_BAR := 84.0
## Gates flown through within this long of each other build a combo.
const GATE_COMBO_WINDOW := 2.5
const KING_ZONES := 3
## All spawn intervals are scaled by this (lower = busier).
const SPAWN_PACE := 0.8
const KING_ZONE_R := 3.6
const KING_ZONE_LIFE := 7.0
const MULT_MILESTONES := [10, 25, 50, 100, 200, 500, 1000, 2000, 5000]
## The multiplier wears off (owner 2026-12-14: "if more geoms aren't collected within 5 seconds to
## keep it growing"): MULT_HOLD seconds after the last pickup it drains back to ×1 over MULT_DRAIN.
const MULT_HOLD := 5.0
const MULT_DRAIN := 0.8
## A close call: an enemy or shot passing this near (squares, beyond the
## two hit circles) without touching you.
const GRAZE_MARGIN := 0.45
## Overtime gets busier: spawns come (1 + seconds past the clock / this)
## times as often.
const OVERTIME_RAMP := 75.0
## The Watcher's tombstones: how many per 1000 square squares of map, and
## their size in squares.
const COVER_DENSITY := 3.2
const COVER_SIZE := Vector2(1.7, 2.3)
## The save's format: older saves are dropped (the bosses changed shape).
const SAVE_VERSION := 3
const SMALL_POP := ["grunt", "wanderer", "duck", "rocket", "neutron", "mini", "proton", "layer", "nufo"]
const BIG_POP := ["well", "ufo", "repulsor", "golden"]

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var sounds: Node
var campaign: Control
var hud_plate: Control  # Fx.HudPlate behind the top bar
var glow: Node2D  # Fx.Glow: additive light over the arena (look only)

## The rules of the game being played (a classic mode or a campaign level).
var rules: Dictionary = {}
var mode := ""  # "evolved", ... or "campaign"
var level_id := 0
var hardcore := false
var drone_kind := ""

var arena_size: Vector2 = Vector2(600, 900)
var view_rect := Rect2()
var view_size := Vector2(600, 400)
var cam := Vector2.ZERO
var shake := 0.0

var player_pos: Vector2 = Vector2.ZERO
var player_prev: Vector2 = Vector2.ZERO
## The ship points where the move stick points; the aim stick only fires.
var ship_dir: Vector2 = Vector2.RIGHT
var thrust: float = 0.0
## Set by the first real touch; from then on the mouse/Enter test controls are off.
var touch_seen: bool = false
var beep_step: int = 99
var invuln_timer: float = 0.0
var respawn_t: float = 0.0
var lives: int = 3
var score: int = 0
var multiplier: int = 1
var peak_mult: int = 1
var bombs: int = 3
var next_bomb_at: int = 0
var next_life_at: int = 0
var bombs_given: int = 0
var lives_given: int = 0
var fire_cooldown_timer: float = 0.0
var spawn_timer: float = 0.0
var elapsed_seconds: float = 0.0
var next_entity_id: int = 1
var kills: int = 0
var gates_passed: int = 0
var geoms_got: int = 0
var bosses_beaten: int = 0
var deaths: int = 0
var gate_combo: int = 0
var gate_combo_t: float = 0.0
var geom_chain: int = 0
var geom_chain_t: float = 0.0
var mult_t: float = MULT_HOLD  ## seconds left before the multiplier starts to wear off
var mult_drain_from: int = 0  ## the multiplier when it started draining (0 = not draining)
var ev_next: Array = []
var gate_t: float = 0.0
var wave_t: float = 0.0
var zone_t: float = 0.0
var rush_index: int = 0
var rush_t: float = -1.0
var boss_events_left: int = 0
var ending: float = -1.0
var won: bool = false
var tick_shown: int = -1
## A campaign "survive" level whose clock has run out: cleared, and still going.
var cleared: bool = false
## This run's moves worth an achievement (kept with the save).
var run := {}
var blast_depth: int = 0
var blast_kills: int = 0

var enemies: Array = []
var bullets: Array = []
var ebullets: Array = []
var particles: Array = []
## Light pools left by explosions (drawn by Fx.Glow, additive): {pos, col, r, age, life}. Look only.
var lights: Array = []
const MAX_LIGHTS := 24
## Dropped by every kill; each one picked up adds 1 to the score multiplier.
## They fade after Core.CRYSTAL_LIFE seconds. Dying resets the multiplier.
var crystals: Array = []
var mines: Array = []
var zones: Array = []
var king_zone: int = -1
var bosses: Array = []
var drones: Array = []
## Ship upgrades (geometry_wars_ship_up.gd): the levels this run flies with ({} outside the
## campaign), the sentry towers out [{pos, life, fire_t}], the flare {pos, life} ({} = none).
var ship_up: Dictionary = {}
var sentries: Array = []
var sentry_t := 0.0
var flare: Dictionary = {}
var flare_t := 0.0
var rays: Array = []
var popups: Array = []
var shockwave_t: float = -1.0  # seconds since the last bomb, -1 = none
var bomb_pos := Vector2.ZERO
## Tombstones the Watcher's beam and shots can't pass (Rect2s in map pixels).
var blocks: Array = []
## A level's walls ("walls": "ring", owner 2026-12-18, his sketch walls.jpg: a
## ring of 8 curved pieces with gaps round the middle of the map). Collision
## pieces [a, b] (each WALL_HALF thick) and the outlines drawn. Built from the
## level's rules, so never saved. They stop you, enemies, boss shots and the
## Watcher's beam; your own shots and the bosses pass through.
var walls: Array = []
## The pause menu's star progress (kit cfg "pause_top"): a bar filling toward
## ★★★ with a line at ★ and ★★ (owner 2026-12-18, "like the Claude usage bar").
var star_bar: Control = null
var wall_pieces: Array = []
const WALL_HALF := 0.6
const WALL_RING := 0.36      # the ring's radius, as a share of the map's width / height
const WALL_GAP := 13.0       # degrees of open gap between two pieces
## The Watcher's beams this frame, cut short at the first tombstone:
## [{from, to, on (firing), half (width)}], drawn by the arena.
var beams: Array = []

var game_active: bool = false
var game_over: bool = false
## Test hook: when set, returns {move, aim, fire} instead of reading input.
var autopilot: Callable

var move_touch_index: int = -1
var move_origin: Vector2 = Vector2.ZERO
var move_value: Vector2 = Vector2.ZERO
var aim_touch_index: int = -1
var aim_origin: Vector2 = Vector2.ZERO
var aim_value: Vector2 = Vector2.ZERO

var game_screen: Control
var view_clip: Control
var arena_canvas: Node2D
var backdrop: Control
var overlay: Control
var _shown_score := -1
var _shown_combo := -1
var joystick_canvas: Node2D
var touch_pad: Control = null        # the shared Pad (null on apps without it)
var _pad_bomb_shown := false
var minimap: Control
var boss_bar: Control
var score_label: Label
var lives_label: Label
## Bombs held, in the top bar: the Pad's own "×N" under its Bomb button is
## too small and dim to read mid-fight (audit 2026-12-12).
var bombs_label: Label
var combo_label: Label
var mult_bar: ColorRect  ## the wear-off clock under the multiplier
var goal_label: Label
var banner: Label
var bomb_button: Button
var pause_button: Button
var finish_button: Button
var result_dialog: Control
var result_box: VBoxContainer
var rotate_hint: Control
var _banner_tw: Tween

func _ready() -> void:
	# IntroFilm.maybe_play(self, "geometry_wars", "res://games/geometry_wars/intro.ogv")   # owner 2026-12-10: opened from the hub only
	if not "--script" in OS.get_cmdline_args():      # not under a tool run (hub.py boxes would count the film, not the Landing)
		IntroFilm.maybe_play(self, "geometry_wars", "res://games/geometry_wars/intro.ogv")   # owner 2026-12-10: opened from the hub only
	preload("res://scripts/games/geometry_wars/geometry_wars_i18n.gd").install(self)
	randomize()
	Orientation.lock_landscape()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("geometry_wars", Campaign.PATH, _progress_score, Callable())
		add_child(cloud)
	# A save from before the Adventure update, or from before the bosses
	# changed shape (2026-10-07), can't be resumed: drop it so Home doesn't
	# offer a Resume that starts a new game.
	var old = SaveUtil.read(SAVE_PATH)
	if old is Dictionary and (not old.has("blob") or int(old.get("v", 0)) < SAVE_VERSION):
		SaveUtil.delete(SAVE_PATH)
	_build_ui()
	resized.connect(_layout)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_game()
	elif what == NOTIFICATION_UNPAUSED:
		# A release that arrived while paused was never seen: forget both thumbs.
		_release_sticks()

func _exit_to_hub() -> void:
	_save_game()
	get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")

func _format_time(s: float) -> String:
	var total := int(maxf(s, 0.0))
	return "%d:%02d" % [int(total / 60), total % 60]

func _sfx(key: String, db: float = 0.0, pitch: float = 1.0, gap_ms: int = 30) -> void:
	if sounds:
		sounds.play(key, db, pitch, gap_ms)

## Quieter when it happens off screen.
func _sfx_at(key: String, pos: Vector2, db: float = 0.0, pitch: float = 1.0, gap_ms: int = 30) -> void:
	var on_screen := Rect2(cam, view_size).grow(Core.U * 2.0).has_point(pos)
	_sfx(key, db + (0.0 if on_screen else -9.0), pitch, gap_ms)

# ---------- input ----------

## Forget both thumbs. A release that arrives while paused is otherwise
## never seen, leaving a stick "held" forever after resuming.
func _release_sticks() -> void:
	if touch_pad != null and is_instance_valid(touch_pad):
		touch_pad.release_all()
	move_touch_index = -1
	aim_touch_index = -1
	move_value = Vector2.ZERO
	aim_value = Vector2.ZERO

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch_seen = true
	if not game_active or game_over:
		_release_sticks()
		return
	if touch_pad != null and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return  # the Pad reads the sticks and the Bomb button
	if event is InputEventScreenTouch:
		if event.pressed and _on_hud_button(event.position):
			return  # a tap on Pause / Bomb isn't a thumbstick
		if event.pressed:
			var is_left: bool = event.position.x < get_viewport_rect().size.x / 2.0
			if is_left and move_touch_index == -1:
				move_touch_index = event.index
				move_origin = event.position
				move_value = Vector2.ZERO
			elif not is_left and aim_touch_index == -1:
				aim_touch_index = event.index
				aim_origin = event.position
				aim_value = Vector2.ZERO
		else:
			if event.index == move_touch_index:
				move_touch_index = -1
				move_value = Vector2.ZERO
			if event.index == aim_touch_index:
				aim_touch_index = -1
				aim_value = Vector2.ZERO
	elif event is InputEventScreenDrag:
		if event.index == move_touch_index:
			move_value = _clamp_stick(event.position - move_origin)
		elif event.index == aim_touch_index:
			aim_value = _clamp_stick(event.position - aim_origin)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		_on_bomb_pressed()

func _on_hud_button(p: Vector2) -> bool:
	for b in [bomb_button, pause_button, finish_button]:
		if b and b.is_visible_in_tree() and b.get_global_rect().grow(8).has_point(p):
			return true
	return false

func _clamp_stick(delta: Vector2) -> Vector2:
	var length: float = delta.length()
	if length > JOYSTICK_RADIUS:
		delta = delta.normalized() * JOYSTICK_RADIUS
	return delta / JOYSTICK_RADIUS

func _get_move_dir() -> Vector2:
	if autopilot.is_valid():
		return (autopilot.call(self).get("move", Vector2.ZERO) as Vector2).limit_length(1.0)
	var v: Vector2 = touch_pad.get_vector("move") if touch_pad != null else Vector2.ZERO
	if move_touch_index != -1:
		v = move_value
	elif v == Vector2.ZERO:
		v = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if v == Vector2.ZERO:
			v = Vector2(
				float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
				float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if v.length() > 1.0:
		v = v.normalized()
	return v

## Returns {dir: Vector2, firing: bool}. Prefers the touch aim stick; falls back
## to mouse-aim + click/Enter-to-fire for desktop testing.
func _get_aim() -> Dictionary:
	if autopilot.is_valid():
		var a: Dictionary = autopilot.call(self)
		var d: Vector2 = a.get("aim", Vector2.ZERO)
		return {"dir": d.normalized() if d != Vector2.ZERO else Vector2.ZERO, "firing": bool(a.get("fire", false))}
	if touch_pad != null:
		var pad_aim: Vector2 = touch_pad.get_vector("aim")
		if pad_aim.length() > 0.0:
			return {"dir": pad_aim.normalized(), "firing": true}
	if aim_touch_index != -1:
		if aim_value.length() > JOYSTICK_DEADZONE:
			return {"dir": aim_value.normalized(), "firing": true}
		return {"dir": Vector2.ZERO, "firing": false}

	# Only the aim stick fires on a touchscreen. A finger on the MOVE stick is
	# also reported as an emulated left-mouse click, which used to make the ship
	# shoot toward that finger while merely flying.
	if touch_seen:
		return {"dir": Vector2.ZERO, "firing": false}

	var mouse_world: Vector2 = get_local_mouse_position() - view_rect.position + cam
	var dir: Vector2 = mouse_world - player_pos
	var firing: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("ui_accept")
	if dir.length() > 0.01:
		return {"dir": dir.normalized(), "firing": firing}
	return {"dir": Vector2.ZERO, "firing": firing}

func can_fire() -> bool:
	return bool(rules.get("gun", true)) and (not rules.get("king", false) or king_zone >= 0) and respawn_t <= 0.0

# ---------- main loop ----------

func _process(delta: float) -> void:
	if touch_pad != null:
		touch_pad.visible = game_active and not game_over   # dialogs and the Landing get every tap
	rotate_hint.visible = get_viewport_rect().size.x < get_viewport_rect().size.y
	if not game_active:
		if game_over and ending >= 0.0:
			_step_effects(delta)
		return
	if ending >= 0.0:
		ending -= delta
		_step_effects(delta)
		_update_camera(delta)
		arena_canvas.queue_redraw()
		if ending < 0.0:
			_show_result()
		return
	delta = minf(delta, 0.05)
	elapsed_seconds += delta
	var u: float = Core.U

	# --- the ship ---
	player_prev = player_pos
	if respawn_t > 0.0:
		respawn_t -= delta
		if respawn_t <= 0.0:
			_respawn()
	else:
		var move_dir: Vector2 = _get_move_dir()
		thrust = move_dir.length()
		if thrust > 0.2:
			ship_dir = ship_dir.slerp(move_dir.normalized(), clampf(delta * 20.0, 0.0, 1.0))
			if Engine.get_process_frames() % 3 == 0:
				arena_canvas.pulse(player_pos - ship_dir * 0.6 * u, 25.0 * thrust, 1.6 * u)
		var pull := Core.well_pull(enemies, player_pos)
		for b in bosses:
			pull += Bosses.pull(b, player_pos)
		player_pos += move_dir * Core.PLAYER_TOP_SPEED * ShipUp.speed_k(ship_up) * u * delta + pull * delta
		player_pos = player_pos.clamp(Vector2.ZERO, arena_size)
		if not blocks.is_empty():
			player_pos = _out_of_blocks(player_pos, PLAYER_RADIUS * u)
		if not walls.is_empty():
			player_pos = _out_of_walls(player_pos, PLAYER_RADIUS * u)

	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
		if invuln_timer < BEEP_WINDOW:
			var step := int(invuln_timer / (BEEP_WINDOW / BEEP_COUNT))
			if step != beep_step:
				beep_step = step
				_sfx("shield_beep", -4.0)
	if shockwave_t >= 0.0:
		shockwave_t += delta
		if shockwave_t > SHOCKWAVE_TIME:
			shockwave_t = -1.0

	# --- King zones (before firing: they decide whether you may) ---
	if rules.king:
		_update_zones(delta)

	# --- firing ---
	var aim: Dictionary = _get_aim()
	var aim_dir: Vector2 = aim.dir
	var firing: bool = aim.firing and aim_dir.length() > 0.01 and can_fire()
	fire_cooldown_timer -= delta
	if firing:
		if fire_cooldown_timer <= 0.0:
			_fire_burst(aim_dir)
			fire_cooldown_timer += FIRE_INTERVAL * ShipUp.fire_k(ship_up)
	elif fire_cooldown_timer < 0.0:
		fire_cooldown_timer = 0.0

	# --- spawning ---
	if respawn_t <= 0.0:
		_spawn_step(delta)

	# --- enemies ---
	# a burning flare draws every chaser to it instead of you (ship upgrade)
	var lure: Vector2 = flare.pos if not flare.is_empty() else player_pos
	for ev in Core.update_enemies(enemies, lure, arena_size, delta, bullets, crystals):
		_on_event(ev)
	if not walls.is_empty():
		for e in enemies:
			if not (e.type in Core.GATES or e.type in Core.FLYBYS):
				e.pos = _out_of_walls(e.pos, Core.radius_e(e))
	var benders: Array = []
	for b in bosses:
		var bd := Bosses.bender(b)
		if not bd.is_empty():
			benders.append(bd)
	Core.update_bullets(bullets, arena_size, delta, enemies, benders)
	Core.update_enemy_bullets(ebullets, arena_size, delta)
	if not blocks.is_empty() or not walls.is_empty():
		_ebullets_on_cover()
	if rules.king:
		Core.push_out_of_zones(enemies, zones)
	for w in enemies:
		if w.type == "well" and w.warm <= 0.0:
			arena_canvas.pulse(w.pos, -45.0 if w.active else -12.0, Core.well_range(w) * 0.7 * u)
	for b in bosses:
		if b.kind == "lord" and float(b.warm) <= 0.0:
			arena_canvas.pulse(b.pos, -70.0, 8.0 * u)

	# --- bosses ---
	for i in range(bosses.size() - 1, -1, -1):
		var b: Dictionary = bosses[i]
		for ev in Bosses.update(b, player_pos, arena_size, delta):
			_on_boss_event(b, ev)
	_bullets_on_bosses()
	_update_beams()

	# --- drones ---
	if not drones.is_empty() and respawn_t <= 0.0:
		var ctx := {"player_pos": player_pos, "ship_dir": ship_dir, "aim_dir": aim_dir, "firing": firing,
			"enemies": enemies, "crystals": crystals, "bosses": bosses, "bullets": bullets, "ebullets": ebullets,
			"arena": arena_size}
		for d in drones:
			for ev in Drones.update(d, ctx, delta):
				_on_drone_event(ev)

	# --- ship upgrades: sentry towers and flares ---
	if not ship_up.is_empty():
		_update_ship_kit(delta)

	# --- hits ---
	for k in Core.resolve_bullet_hits(bullets, enemies, BULLET_RADIUS * u):
		_on_kill(k)
	for mi in Core.bullets_on_mines(bullets, mines, BULLET_RADIUS * u):
		if mi < mines.size():
			_detonate_mine(mi)
	if respawn_t <= 0.0:
		for mi in Core.update_mines(mines, player_pos, PLAYER_RADIUS * u, delta):
			if mi < mines.size():
				_detonate_mine(mi)
		_check_gates()
	else:
		Core.update_mines(mines, Vector2(-9999, -9999), 0.0, delta)

	var picked: int = Core.update_crystals(crystals, player_pos, delta, ShipUp.magnet_k(ship_up)) if respawn_t <= 0.0 else 0
	if picked > 0:
		_add_geoms(picked)
	geom_chain_t -= delta
	gate_combo_t -= delta
	_wear_multiplier(delta)

	_step_effects(delta)

	if respawn_t <= 0.0 and invuln_timer <= 0.0:
		var hit := Core.player_hit(player_pos, enemies, PLAYER_RADIUS * u) or Core.enemy_bullet_hit(player_pos, ebullets, PLAYER_RADIUS * u)
		if not hit:
			for b in bosses:
				if Bosses.touches(b, player_pos, PLAYER_RADIUS * u):
					hit = true
					break
		if not hit:
			hit = _beam_hits_player()
		if hit:
			_on_player_hit()
		else:
			_count_grazes()

	_check_goal()
	_update_audio()
	_update_camera(delta)
	_update_hud()
	arena_canvas.queue_redraw()
	joystick_canvas.queue_redraw()
	# minimap.queue_redraw()  (minimap hidden 2026-12-14)
	boss_bar.queue_redraw()

## Sparks, popups, snipe rays, the wake of bullets in the grid.
func _step_effects(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.age += delta
		if p.age >= p.lifetime:
			particles.remove_at(i)
			continue
		p.pos += p.vel * delta
		p.vel *= maxf(0.0, 1.0 - 2.4 * delta)
	for i in range(lights.size() - 1, -1, -1):
		lights[i].age = float(lights[i].age) + delta
		if float(lights[i].age) >= float(lights[i].life):
			lights.remove_at(i)
	for i in range(popups.size() - 1, -1, -1):
		popups[i].age = float(popups[i].age) + delta
		if float(popups[i].age) >= 1.2:
			popups.remove_at(i)
	for i in range(rays.size() - 1, -1, -1):
		rays[i].age = float(rays[i].age) + delta
		if float(rays[i].age) >= 0.25:
			rays.remove_at(i)
	if Engine.get_process_frames() % 3 == 0:
		var u: float = Core.U
		for i in range(0, bullets.size(), 2):
			arena_canvas.pulse(bullets[i].pos, 24.0, 0.9 * u)
	shake = maxf(0.0, shake - delta * 2.5)

## Three shots in a tight triangle: the middle one leads, and is faster and
## longer-ranged than its two wingmen.
func _fire_burst(dir: Vector2) -> void:
	var u: float = Core.U
	var side := Vector2(-dir.y, dir.x)
	var muzzle: Vector2 = player_pos + dir * 0.6 * u
	bullets.append({"pos": muzzle + dir * 0.3 * u, "vel": dir * MID_BULLET_SPEED * u, "life": MID_BULLET_LIFE})
	for s in [-1.0, 1.0]:
		bullets.append({"pos": muzzle + side * s * 0.32 * u, "vel": dir.rotated(s * 0.04) * BULLET_SPEED * u, "life": BULLET_LIFE})
	_sfx("shot", -7.0, randf_range(0.93, 1.07), 55)

## A shower of sparks in `color`.
func _spark_burst(pos: Vector2, color: Color, n: int, speed: float = 1.0) -> void:
	var u: float = Core.U
	# One light pool per burst, bigger for bigger blasts (look only).
	if n >= 5:
		if lights.size() >= MAX_LIGHTS:
			lights.remove_at(0)
		lights.append({"pos": pos, "col": color, "r": clampf(1.6 + n * 0.08, 2.0, 9.0) * u * speed, "age": 0.0, "life": clampf(0.25 + n * 0.006, 0.3, 1.1)})
	for i in n:
		if particles.size() >= MAX_PARTICLES:
			return
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * randf_range(3.0, 13.0) * u * speed
		particles.append({"pos": pos, "vel": v, "age": 0.0, "lifetime": randf_range(0.35, 0.8), "color": color, "len": randf_range(0.4, 1.0) * u})

func _popup(pos: Vector2, text: String, color: Color, size: int = 22) -> void:
	if popups.size() < 30:
		popups.append({"pos": pos, "text": text, "color": color, "age": 0.0, "size": size})

func _new_id() -> int:
	next_entity_id += 1
	return next_entity_id

func _add_enemies(list: Array, sound: bool = true) -> void:
	if list.is_empty():
		return
	for e in list:
		if enemies.size() >= MAX_ENEMIES and not e.type in Core.GATES:
			break
		e.id = _new_id()
		enemies.append(e)
	if sound:
		var e0: Dictionary = list[0]
		var key: String = "spawn_" + ("gate" if e0.type == "golden" else ("well" if e0.type == "proton" else e0.type))
		if e0.type != "proton" and e0.type != "mini":
			_sfx_at(key, e0.pos, -3.0, 1.0, 140)

# ---------- spawning ----------

func _spawn_step(delta: float) -> void:
	var u: float = Core.U
	# The steady trickle.
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		var rate: Array = rules.rate
		var k: float = clampf(elapsed_seconds / float(rate[2]), 0.0, 1.0)
		var over := _overtime()
		spawn_timer = lerpf(float(rate[0]), float(rate[1]), k) * SPAWN_PACE / (1.0 + over / OVERTIME_RAMP)
		var table: Dictionary = {}
		if rules.spawn is String:
			table = Core.spawn_table(elapsed_seconds * float(rules.ramp_speed))
		else:
			table = rules.spawn
		# The swarm thickens: more spawns per tick as the game goes on.
		var groups := 1 + mini(3, int(elapsed_seconds * float(rules.ramp_speed) / 35.0)) + mini(2, int(over / 45.0))
		for i in groups:
			if table.is_empty() or enemies.size() >= MAX_ENEMIES:
				break
			_add_enemies(Core.spawn_group(arena_size, elapsed_seconds, player_pos, table), i == 0)
	# Timed events (hordes, rings, bosses...).
	var evs: Array = rules.events
	for i in evs.size():
		if elapsed_seconds >= float(ev_next[i]):
			var ev: Array = evs[i]
			ev_next[i] = float(ev_next[i]) + float(ev[1]) if float(ev[1]) > 0.0 else INF
			_fire_event(ev)
	# Gates keep coming.
	if not (rules.gates as Array).is_empty():
		gate_t -= delta
		if gate_t <= 0.0:
			gate_t = float(rules.gates[0])
			var n := 0
			for e in enemies:
				if e.type in Core.GATES:
					n += 1
			if n < int(rules.gates[1]):
				_add_enemies(Core.spawn_of("gate", arena_size, player_pos))
	# Walls of rockets.
	if not (rules.waves as Array).is_empty():
		wave_t -= delta
		if wave_t <= 0.0:
			var k2: float = clampf(elapsed_seconds / 150.0, 0.0, 1.0)
			wave_t = lerpf(float(rules.waves[0]), float(rules.waves[1]), k2)
			_add_enemies(Core.rocket_wall(arena_size, randi() % 4, maxf(2.2, 4.0 - k2 * 1.5)))
	# Boss Rush: the next boss after a breather.
	if rush_t >= 0.0:
		rush_t -= delta
		if rush_t < 0.0:
			var next: Array = rules.rush[rush_index]
			rush_index += 1
			_spawn_boss(str(next[0]), int(next[1]))

func _fire_event(ev: Array) -> void:
	var what: String = ev[2]
	var arg: String = str(ev[3])
	var n: int = int(ev[4])
	var u: float = Core.U
	match what:
		"horde":
			if arg == "mayfly":
				_add_enemies(Core.spawn_of("mayfly", arena_size, player_pos, n))
			else:
				var corner := Core.horde_corner(arena_size, player_pos)
				var list: Array = []
				for i in n:
					var p := (corner + Vector2(randf_range(-2, 2), randf_range(-2, 2)) * u).clamp(Vector2.ZERO, arena_size)
					list.append(Core.make_enemy(0, arg, p, Core.WARM_TIME + randf() * 0.4))
				_add_enemies(list)
		"cluster":
			# A pack arriving at one spot near the edge of the fight.
			var count := n + int(elapsed_seconds / 25.0)
			var spot := _edge_spot()
			var list: Array = []
			for i in count:
				var p := (spot + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5)) * u).clamp(Vector2.ZERO, arena_size)
				list.append(Core.make_enemy(0, arg, p, Core.WARM_TIME + randf() * 0.3))
			_add_enemies(list)
		"ring":
			_add_enemies(Core.ring_of(arg, player_pos, 8.0, n, arena_size))
		"line":
			_add_enemies(Core.rocket_line(arena_size, player_pos, maxi(3, n)))
		"wall":
			_add_enemies(Core.rocket_wall(arena_size, randi() % 4, float(arg) if arg != "" else 3.0))
		"nufo":
			_add_enemies(Core.nufo_horde(arena_size, player_pos, maxi(4, n)))
		"ufo":
			_add_enemies(Core.spawn_of("ufo", arena_size, player_pos))
		"spawn":
			var list: Array = []
			for i in n:
				list.append_array(Core.spawn_of(arg, arena_size, player_pos))
			_add_enemies(list)
		"gates", "golden":
			for i in maxi(1, n):
				_add_enemies(Core.spawn_of("golden" if what == "golden" else "gate", arena_size, player_pos))
		"boss":
			boss_events_left -= 1
			_spawn_boss(arg, n)

## A spot on the map's edge within reach of the player.
func _edge_spot() -> Vector2:
	var u: float = Core.U
	var near := (player_pos + Vector2(randf_range(-14, 14), randf_range(-9, 9)) * u).clamp(Vector2(u, u), arena_size - Vector2(u, u))
	match randi() % 4:
		0:
			return Vector2(1.5 * u, near.y)
		1:
			return Vector2(arena_size.x - 1.5 * u, near.y)
		2:
			return Vector2(near.x, 1.5 * u)
	return Vector2(near.x, arena_size.y - 1.5 * u)

func _spawn_boss(kind: String, tier: int) -> void:
	var u: float = Core.U
	# Across the map from the player, but not in a corner.
	var p := arena_size - player_pos
	p = p.clamp(Vector2(7, 7) * u, arena_size - Vector2(7, 7) * u)
	if p.distance_to(player_pos) < 9.0 * u:
		p = (player_pos + Vector2(12, 0).rotated(randf() * TAU) * u).clamp(Vector2(7, 7) * u, arena_size - Vector2(7, 7) * u)
	var b := Bosses.make(kind, p, tier, rules.get("boss_mods", {}))
	b.deaths_at = deaths  # a flawless kill: no life lost while it was out
	bosses.append(b)
	if kind == "watcher" and blocks.is_empty() and walls.is_empty():
		_place_cover(b)
	_sfx("boss_warn", 0.0, 1.0, 400)
	_show_banner("⚠ " + tr(Bosses.name_of(b)).to_upper() + " ⚠", Bosses.color_of(b))
	shake = 0.6

# ---------- events ----------

func _on_event(ev: Dictionary) -> void:
	var u: float = Core.U
	match ev.kind:
		"gear_pop":
			_spark_burst(ev.pos, Core.color_of("gear"), 16)
			arena_canvas.pulse(ev.pos, 120.0, 4.0 * u)
			_sfx_at("pop_m", ev.pos)
		"gulp":
			_sfx_at("well_gulp", ev.pos, -2.0, 1.0 + float(ev.n) * 0.04, 80)
			arena_canvas.pulse(ev.pos, -120.0, 4.0 * u)
		"well_burst":
			# The bubble pops, everything goes quiet... then the skittering.
			_spark_burst(ev.pos, Core.color_of("well"), 50, 1.4)
			_spark_burst(ev.pos, Core.color_of("proton"), 30, 1.0)
			arena_canvas.pulse(ev.pos, 500.0, 10.0 * u)
			shake = maxf(shake, 0.5)
			_sfx("well_pop", 2.0, 1.0, 0)
			if sounds:
				sounds.duck(1.1)
			var list: Array = []
			for i in int(ev.n):
				var a := TAU * i / float(ev.n) + randf() * 0.4
				var pr := Core.make_enemy(0, "proton", ev.pos + Vector2(cos(a), sin(a)) * 0.8 * u)
				pr.vel = Vector2(cos(a), sin(a)) * randf_range(7.0, 11.0) * u
				list.append(pr)
			_add_enemies(list, false)
		"mine":
			if mines.size() < Core.MAX_MINES:
				mines.append({"pos": ev.pos, "age": 0.0})
				_sfx_at("mine_drop", ev.pos, -6.0, 1.0, 200)
		"charge":
			_sfx_at("repulsor_charge", ev.pos, -2.0, 1.0, 150)
		"gate_gone":
			_spark_burst(ev.pos, Core.color_of("golden"), 10, 0.5)

func _on_boss_event(b: Dictionary, ev: Dictionary) -> void:
	var u: float = Core.U
	match ev.kind:
		"spawn":
			if enemies.size() >= BOSS_MINION_CAP and ev.type != "well":
				return  # a crowded map: the boss holds its minions back
			var e := Core.make_enemy(0, str(ev.type), (ev.pos as Vector2).clamp(Vector2.ZERO, arena_size), Core.WARM_TIME)
			if ev.get("active", false):
				e.active = true
			_add_enemies([e], ev.type == "well")
		"shots":
			ebullets.append_array(ev.list)
			_sfx_at("enemy_shot", b.pos, -4.0, randf_range(0.9, 1.1), 90)
		"phase":
			_sfx("boss_phase", 0.0, 1.0, 500)
			shake = maxf(shake, 0.8)
			arena_canvas.pulse(ev.pos, 600.0, 10.0 * u)
			_popup(ev.pos, tr("ENRAGED!"), Color(1, 0.3, 0.3), 30)
		"part":
			_spark_burst(ev.pos, ev.color, 26, 1.2)
			arena_canvas.pulse(ev.pos, 300.0, 5.0 * u)
			_sfx_at("boss_part", ev.pos, 0.0, randf_range(0.95, 1.05), 60)
			var pts := 250 * multiplier
			score += pts
			_popup(ev.pos, _num(pts), Color(1, 0.9, 0.5))
			for i in 3:
				_drop_geom(ev.pos, 1)
		"line":
			_add_enemies(Core.rocket_line(arena_size, player_pos, maxi(3, int(ev.n))))
		"aim":
			_sfx_at("beam_charge", b.pos, -2.0, 1.0, 300)
		"beam":
			if ev.on:
				_sfx_at("beam_fire", b.pos, 0.0, 1.0, 300)
				shake = maxf(shake, 0.45)
		"shield":
			if ev.on:
				_sfx("shield_up", 0.0, 1.0, 500)
				_show_banner(tr("THE SHIELD IS BACK!"), Bosses.color_of(b))
			else:
				run.shields = int(run.get("shields", 0)) + 1
				_sfx("shield_down", 2.0, 1.0, 500)
				_show_banner(tr("SHIELD DOWN!"), Color(1, 0.95, 0.5))
				arena_canvas.shock(ev.pos, 1.0)
				shake = maxf(shake, 0.9)
		"tell":
			_sfx_at("tail_rattle", b.pos, 0.0, 1.0, 400)
		"whip":
			_sfx_at("whip", ev.pos, 0.0, randf_range(0.95, 1.05), 300)
		"snap":
			_sfx_at("snap", ev.pos, -2.0, randf_range(0.9, 1.1), 150)

func _bullets_on_bosses() -> void:
	if bosses.is_empty():
		return
	var u: float = Core.U
	var br := BULLET_RADIUS * u
	for bi in range(bullets.size() - 1, -1, -1):
		var p: Vector2 = bullets[bi].pos
		for b in bosses:
			var ev: Array = []
			var res := Bosses.bullet_hit(b, p, br, ev)
			if res == "":
				continue
			bullets.remove_at(bi)
			match res:
				"block":
					_sfx_at("boss_block", p, -6.0, randf_range(0.9, 1.1), 70)
				"hit":
					score += 5 * multiplier
					_sfx_at("boss_hit", p, -4.0, randf_range(0.92, 1.08), 60)
			for e in ev:
				_on_boss_event(b, e)
			break
	_check_bosses_dead()

func _check_bosses_dead() -> void:
	var u: float = Core.U
	for i in range(bosses.size() - 1, -1, -1):
		var b: Dictionary = bosses[i]
		if not Bosses.is_dead(b):
			continue
		bosses.remove_at(i)
		bosses_beaten += 1
		if deaths == int(b.get("deaths_at", -1)):
			run.flawless_bosses = int(run.get("flawless_bosses", 0)) + 1
		var pos: Vector2 = b.pos
		var col := Bosses.color_of(b)
		_spark_burst(pos, col, 120, 2.0)
		_spark_burst(pos, Color.WHITE, 60, 1.5)
		arena_canvas.shock(pos, 1.4)
		shake = 1.4
		overlay.flash(Color(1, 1, 1), 0.55)
		_sfx("boss_die", 2.0, 1.0, 0)
		SoundLib.play(self, "scifi/low_frequency_explosion", -4.0)
		var pts: int = int(int(Bosses.POINTS.get(b.kind, 20000)) * (1.0 + 0.25 * (int(b.get("tier", 1)) - 1))) * multiplier
		score += pts
		_popup(pos, _num(pts), Color(1, 0.95, 0.5), 40)
		for k in 6:
			crystals.append({"pos": pos + Vector2(randf_range(-2, 2), randf_range(-2, 2)) * u, "age": -2.0, "v": 10})
		for k in 20:
			_drop_geom(pos + Vector2(randf_range(-2.5, 2.5), randf_range(-2.5, 2.5)) * u, 1)
		# Its minions and shots go with it.
		for e in enemies:
			_spark_burst(e.pos, Core.color_of(e.type), 3)
		enemies = enemies.filter(func(e): return e.type in Core.GATES)
		ebullets.clear()
		if not (rules.get("rush", []) as Array).is_empty() and rush_index < (rules.rush as Array).size() and bosses.is_empty():
			rush_t = 3.0
		if b.kind == "watcher" and not bosses.any(func(o): return o.kind == "watcher"):
			_crumble_cover()
		if rules.campaign and bosses.is_empty() and boss_events_left <= 0:
			_on_level_bosses_beaten()
		elif rules.campaign and bosses.is_empty() and boss_events_left > 0:
			# Beat one boss before the next is due: it comes in 3 s, no waiting
			# around (boss levels end on the last kill, owner 2026-12-18).
			for j in (rules.events as Array).size():
				if str(rules.events[j][2]) == "boss" and float(ev_next[j]) != INF:
					ev_next[j] = minf(float(ev_next[j]), elapsed_seconds + 3.0)

## Sentry towers drop where you are on a timer and zap the nearest enemy in reach; a flare
## pops out behind you when an enemy gets close and burns for a while (ShipUp header).
func _update_ship_kit(delta: float) -> void:
	var u: float = Core.U
	var sl := ShipUp.lv(ship_up, "sentry")
	if sl > 0 and respawn_t <= 0.0:
		sentry_t -= delta
		if sentry_t <= 0.0:
			sentry_t = float(ShipUp.SENTRY_EVERY[sl])
			sentries.append({"pos": player_pos, "life": float(ShipUp.SENTRY_LIFE[sl]), "fire_t": 0.3})
			_sfx("zone_on", -8.0, 1.5, 200)
	for i in range(sentries.size() - 1, -1, -1):
		var s: Dictionary = sentries[i]
		s.life = float(s.life) - delta
		if float(s.life) <= 0.0:
			_spark_burst(s.pos, ShipUp.COLOR, 10, 0.6)
			sentries.remove_at(i)
			continue
		s.fire_t = float(s.fire_t) - delta
		if float(s.fire_t) > 0.0:
			continue
		var best := ShipUp.SENTRY_RANGE * u
		var target := Vector2.INF
		for e in enemies:
			if float(e.warm) > 0.0 or e.type in Core.GATES:
				continue
			var d: float = (e.pos as Vector2).distance_to(s.pos)
			if d < best:
				best = d
				target = e.pos
		for b in bosses:
			var d: float = (b.pos as Vector2).distance_to(s.pos)
			if d < best:
				best = d
				target = b.pos
		if target != Vector2.INF:
			s.fire_t = ShipUp.SENTRY_FIRE
			var dir: Vector2 = (target - (s.pos as Vector2)).normalized()
			bullets.append({"pos": (s.pos as Vector2) + dir * 0.5 * u, "vel": dir * MID_BULLET_SPEED * u, "life": MID_BULLET_LIFE})
	var fl := ShipUp.lv(ship_up, "flare")
	if fl > 0:
		if not flare.is_empty():
			flare.life = float(flare.life) - delta
			flare.pos = (flare.pos as Vector2) + (flare.vel as Vector2) * delta
			flare.vel = (flare.vel as Vector2) * maxf(0.0, 1.0 - 2.0 * delta)
			flare.pos = (flare.pos as Vector2).clamp(Vector2.ZERO, arena_size)
			if float(flare.life) <= 0.0:
				_spark_burst(flare.pos, ShipUp.COLOR, 16, 0.8)
				flare = {}
		elif respawn_t <= 0.0:
			flare_t -= delta
			if flare_t <= 0.0:
				var near := ShipUp.FLARE_TRIGGER * u
				for e in enemies:
					if float(e.warm) <= 0.0 and not (e.type in Core.GATES) and (e.pos as Vector2).distance_to(player_pos) < near:
						var back := -ship_dir if ship_dir.length() > 0.1 else Vector2.LEFT
						flare = {"pos": player_pos, "vel": back * 9.0 * u, "life": ShipUp.FLARE_LIFE}
						flare_t = float(ShipUp.FLARE_EVERY[fl])
						_spark_burst(player_pos, ShipUp.COLOR, 12, 0.7)
						_sfx("zone_on", -6.0, 0.8, 200)
						break

func _on_drone_event(ev: Dictionary) -> void:
	match ev.kind:
		"kills":
			for k in ev.list:
				_on_kill(k)
			if drone_kind == "ram":
				_sfx("ram", -4.0, randf_range(0.9, 1.1), 80)
		"geoms":
			_add_geoms(int(ev.v))
		"boss":
			Bosses.damage(ev.boss, int(ev.n), ev.get("at", Vector2.INF), 2.5 * Core.U)
			_check_bosses_dead()
		"ray":
			rays.append({"from": ev.from, "to": ev.to, "age": 0.0})
			_sfx("snipe", -4.0, randf_range(0.95, 1.05), 100)
		"shot":
			_sfx("drone_shot", -10.0, 1.0, 120)
		"hurt":
			_spark_burst(ev.pos, Drones.color_of(drone_kind), 6, 0.6)
			_sfx("boss_block", -10.0, 1.4, 120)
		"down":
			_spark_burst(ev.pos, Drones.color_of(drone_kind), 24, 1.0)
			_popup(ev.pos, tr("Familiar down!"), Color(1, 0.4, 0.45), 24)
			_sfx("boss_part", -4.0, 1.3, 200)
		"back":
			_sfx("zone_on", -8.0, 1.2, 200)

func _add_geoms(v: int) -> void:
	var before := multiplier
	multiplier += v
	geoms_got += v
	peak_mult = maxi(peak_mult, multiplier)
	geom_chain = geom_chain + 1 if geom_chain_t > 0.0 else 0
	geom_chain_t = 0.35
	mult_t = MULT_HOLD
	mult_drain_from = 0
	_sfx("geom", -2.0, 1.0 + minf(geom_chain, 14) * 0.055, 20)
	for m in MULT_MILESTONES:
		if before < m and multiplier >= m:
			_sfx("mult", 0.0, 1.0, 0)
			_popup(player_pos + Vector2(0, -1.5) * Core.U, "×%d!" % m, Color(0.4, 1.0, 0.55), 30)

## No pickup for MULT_HOLD seconds: the multiplier drains back to ×1 over MULT_DRAIN seconds
## (a pickup during the drain keeps what is left and starts the clock again).
func _wear_multiplier(delta: float) -> void:
	if multiplier <= 1:
		mult_t = MULT_HOLD
		mult_drain_from = 0
		return
	mult_t -= delta
	if mult_t > 0.0:
		return
	if mult_drain_from == 0:
		mult_drain_from = multiplier
		_sfx("mult", -10.0, 0.55, 300)
	multiplier = maxi(1, roundi(lerpf(float(mult_drain_from), 1.0, clampf(-mult_t / MULT_DRAIN, 0.0, 1.0))))

func _drop_geom(pos: Vector2, v: int) -> void:
	if crystals.size() < MAX_CRYSTALS:
		crystals.append({"pos": pos, "age": 0.0, "v": v})

## Points (times the multiplier), sparks, a ripple through the grid, and
## geoms to collect. Spinners split in three, wells blow up their neighbours.
## `bonus` multiplies the points (gate combos, gold shots).
func _on_kill(k: Dictionary, bonus: float = 1.0) -> void:
	var u: float = Core.U
	var type: String = k.type
	var eaten := int(k.get("eaten", 0))
	var pts := int(Core.POINTS.get(type, 10))
	if type == "well":
		pts += 100 * eaten
	if k.get("gold", false):
		bonus *= 4.0
	var got := int(pts * multiplier * bonus)
	score += got
	kills += 1
	var big: bool = type in BIG_POP or type == "snake"
	_spark_burst(k.pos, Core.color_of(type), 30 if big else 12)
	arena_canvas.pulse(k.pos, 380.0 if type == "well" else (200.0 if big else 110.0), (8.0 if big else 3.5) * u)
	if type == "mayfly":
		_sfx_at("pop_tiny", k.pos, -4.0, randf_range(0.9, 1.2), 25)
	elif type in SMALL_POP:
		_sfx_at("pop_s", k.pos, -2.0, randf_range(0.85, 1.2), 30)
	elif big:
		_sfx_at("pop_l", k.pos, 0.0, randf_range(0.9, 1.1), 60)
	else:
		_sfx_at("pop_m", k.pos, -1.0, randf_range(0.9, 1.15), 40)
	if got >= 1000 or k.get("gold", false):
		_popup(k.pos, _num(got), Color(1, 0.85, 0.3) if k.get("gold", false) else Color(1, 1, 1))

	var drops := int(Core.GEOMS.get(type, 1)) + eaten
	if type == "ufo":
		for i in 2:  # the huge ones: +10 multiplier each
			_drop_geom(k.pos + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * u, 10)
	else:
		for i in drops:
			var jitter := Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) * u if drops > 1 else Vector2.ZERO
			_drop_geom(k.pos + jitter, 1)

	if type == "spinner":
		var kids: Array = []
		for i in 3:
			var a := TAU * i / 3.0 + randf() * 0.5
			var kid := Core.make_enemy(0, "mini", k.pos + Vector2(cos(a), sin(a)) * 0.6 * u)
			kid.vel = Vector2(cos(a), sin(a)) * 8.0 * u
			kids.append(kid)
		_add_enemies(kids, false)
	elif type == "well":
		shake = maxf(shake, 0.4)
		run.biggest_well = maxi(int(run.get("biggest_well", 0)), eaten)
		_chain_begin()
		var hit := Core.blast(enemies, k.pos, 4.5 * u)
		blast_kills += hit.size()
		for kk in hit:
			_on_kill(kk)
		_chain_end()
	_check_extras()

func _check_extras() -> void:
	while int(rules.bomb_every) > 0 and score >= next_bomb_at:
		bombs_given += 1
		next_bomb_at += _extra_gap(int(rules.bomb_every), bombs_given)
		if bombs < MAX_BOMBS:
			bombs += 1
			_sfx("extra_bomb", 0.0, 1.0, 300)
			_popup(player_pos + Vector2(0, -2) * Core.U, tr("+1 Bomb"), Color(1, 0.6, 0.25), 24)
	while int(rules.life_every) > 0 and score >= next_life_at:
		lives_given += 1
		next_life_at += _extra_gap(int(rules.life_every), lives_given)
		if int(rules.lives) > 0 and lives < MAX_LIVES:
			lives += 1
			_sfx("extra_life", 0.0, 1.0, 300)
			_popup(player_pos + Vector2(0, -2.5) * Core.U, tr("+1 Life"), Color(0.5, 1, 0.6), 26)

## Points from the k-th extra bomb / life to the next one.
func _extra_gap(every: int, k: int) -> int:
	return int(every * (1.0 + EXTRA_GROWTH * k) / EXTRA_EASE * pow(EXTRA_LATE, maxi(0, k - EXTRA_FLAT)))

## Flying through the middle of a gate blows it up, and everything near it.
func _check_gates() -> void:
	var u: float = Core.U
	for i in range(enemies.size() - 1, -1, -1):
		if i >= enemies.size():
			continue
		var g: Dictionary = enemies[i]
		if not g.type in Core.GATES or not Core.gate_crossed(g, player_prev, player_pos):
			continue
		enemies.remove_at(i)
		gates_passed += 1
		gate_combo = gate_combo + 1 if gate_combo_t > 0.0 else 1
		gate_combo_t = GATE_COMBO_WINDOW
		run.best_combo = maxi(int(run.get("best_combo", 0)), gate_combo)
		var bonus := 1.0 + (gate_combo - 1) * 0.5
		var golden: bool = g.type == "golden"
		var pts := int(int(Core.POINTS[g.type]) * multiplier * bonus)
		score += pts
		var col := Core.color_of(g.type)
		_spark_burst(g.pos, col, 40, 1.5)
		_spark_burst(g.pos, Color(1, 1, 0.9), 20, 1.0)
		arena_canvas.pulse(g.pos, 700.0, Core.GATE_BLAST * 1.6 * u)
		shake = maxf(shake, 0.35)
		_sfx("gate_boom", 0.0, minf(1.0 + (gate_combo - 1) * 0.08, 1.8), 0)
		var label := _num(pts) if gate_combo <= 1 else "%s  ×%d" % [_num(pts), gate_combo]
		_popup(g.pos, label, col.lightened(0.3), 26 if gate_combo <= 1 else 30)
		for k in int(Core.GEOMS[g.type]):
			_drop_geom(g.pos + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5)) * u, 1)
		_chain_begin()
		var hit := Core.blast(enemies, g.pos, Core.GATE_BLAST * (1.4 if golden else 1.0) * u)
		blast_kills += hit.size()
		for kk in hit:
			_on_kill(kk, bonus)
		for b in bosses:
			if b.kind == "warden":
				Bosses.damage(b, 25, g.pos, Core.GATE_BLAST * 1.3 * u)
			elif (b.pos as Vector2).distance_to(g.pos) < Core.GATE_BLAST * u + Bosses.body_radius(b):
				Bosses.damage(b, 25)
		_check_bosses_dead()
		# Mines in the blast go up too.
		for mi in range(mines.size() - 1, -1, -1):
			if mi < mines.size() and (mines[mi].pos as Vector2).distance_to(g.pos) < Core.GATE_BLAST * u:
				_detonate_mine(mi)
		_chain_end()

## A mine blows up the enemies around it, and sets off its neighbours.
func _detonate_mine(mi: int) -> void:
	var u: float = Core.U
	var pos: Vector2 = mines[mi].pos
	mines.remove_at(mi)
	_spark_burst(pos, Color(1.0, 0.35, 0.3), 26, 1.2)
	arena_canvas.pulse(pos, 450.0, Core.MINE_BLAST * 1.5 * u)
	_sfx_at("mine_boom", pos, 0.0, randf_range(0.9, 1.1), 50)
	shake = maxf(shake, 0.25)
	_chain_begin()
	var hit := Core.blast(enemies, pos, Core.MINE_BLAST * u)
	blast_kills += hit.size()
	for kk in hit:
		_on_kill(kk)
	for i in range(mines.size() - 1, -1, -1):
		if i < mines.size() and (mines[i].pos as Vector2).distance_to(pos) < Core.MINE_BLAST * u:
			_detonate_mine(i)
			break  # the chain carries on from there
	_chain_end()

## A blast (a seal, a charm, a black hole) and everything it sets off count
## as one chain reaction, for "Biggest chain reaction".
func _chain_begin() -> void:
	if blast_depth == 0:
		blast_kills = 0
	blast_depth += 1

func _chain_end() -> void:
	blast_depth -= 1
	if blast_depth == 0:
		run.best_chain = maxi(int(run.get("best_chain", 0)), blast_kills)

# ---------- the Watcher's tombstones and beams ----------

## Tombstones scattered round the map when a Watcher arrives: its beam and
## shots stop at them, your pins fly through, and you can't (owner,
## 2026-10-07: "the player needs to hide behind something").
func _place_cover(b: Dictionary) -> void:
	var u: float = Core.U
	var area := arena_size.x * arena_size.y / (u * u)
	var n := clampi(int(area / 1000.0 * COVER_DENSITY), 6, 16)
	var sz := COVER_SIZE * u
	var lo := Vector2(4, 4) * u
	var hi := arena_size - lo
	var tries := 0
	while blocks.size() < n and tries < 600:
		tries += 1
		var c := Vector2(randf_range(lo.x, hi.x), randf_range(lo.y, hi.y))
		if c.distance_to(player_pos) < 4.0 * u or c.distance_to(b.pos) < 8.0 * u:
			continue
		# Not in a corner: that's where a Warden's crystals stand.
		var corner := Vector2(minf(c.x, arena_size.x - c.x), minf(c.y, arena_size.y - c.y))
		if corner.length() < 8.0 * u:
			continue
		var ok := true
		for r in blocks:
			if (r as Rect2).get_center().distance_to(c) < 7.0 * u:
				ok = false
				break
		if ok:
			blocks.append(Rect2(c - sz / 2.0, sz))
	for r in blocks:
		_spark_burst((r as Rect2).get_center(), Color(0.75, 0.8, 0.95), 8, 0.6)
	_sfx("zone_on", -2.0, 0.7, 0)

## The Watcher is gone: its tombstones crumble.
func _crumble_cover() -> void:
	for r in blocks:
		_spark_burst((r as Rect2).get_center(), Color(0.75, 0.8, 0.95), 14, 0.9)
	if not blocks.is_empty():
		_sfx("mine_boom", -6.0, 0.6, 0)
	blocks.clear()
	beams.clear()

## Pushes a circle out of every tombstone it overlaps.
func _out_of_blocks(p: Vector2, r: float) -> Vector2:
	for b in blocks:
		var rect: Rect2 = b
		var q := p.clamp(rect.position, rect.end)
		var off := p - q
		var d := off.length()
		if d >= r:
			continue
		if d > 0.001:
			p = q + off / d * r
		else:
			# The centre got inside: out the nearest side.
			var gaps := [p.x - rect.position.x, rect.end.x - p.x, p.y - rect.position.y, rect.end.y - p.y]
			var side := gaps.find(gaps.min())
			match side:
				0: p.x = rect.position.x - r
				1: p.x = rect.end.x + r
				2: p.y = rect.position.y - r
				_: p.y = rect.end.y + r
	return p

## Enemy shots stop at a tombstone or a wall.
func _ebullets_on_cover() -> void:
	for i in range(ebullets.size() - 1, -1, -1):
		var p: Vector2 = ebullets[i].pos
		var stop := false
		for b in blocks:
			if (b as Rect2).has_point(p):
				stop = true
				break
		if not stop and not walls.is_empty():
			stop = _in_wall(p, float(ebullets[i].get("r", 0.25)) * Core.U)
		if stop:
			if particles.size() < MAX_PARTICLES - 50:
				_spark_burst(p, Color(1.0, 0.4, 0.6), 3, 0.4)
			ebullets.remove_at(i)

## How far a ray from `from` along `dir` goes before a tombstone (or `far`).
func _ray_to_cover(from: Vector2, dir: Vector2, far: float) -> float:
	var best := far
	for b in blocks:
		var rect: Rect2 = b
		var t0 := 0.0
		var t1 := far
		var hit := true
		for ax in 2:
			var o: float = from[ax]
			var d: float = dir[ax]
			var lo: float = rect.position[ax]
			var hi: float = rect.end[ax]
			if absf(d) < 0.00001:
				if o < lo or o > hi:
					hit = false
					break
			else:
				var a := (lo - o) / d
				var c := (hi - o) / d
				t0 = maxf(t0, minf(a, c))
				t1 = minf(t1, maxf(a, c))
				if t0 > t1:
					hit = false
					break
		if hit and t0 < best:
			best = t0
	for w in walls:
		best = minf(best, _ray_to_capsule(from, dir, best, w[0], w[1], WALL_HALF * Core.U))
	return best

## How far a ray goes before a thick wall piece (a capsule round a..b), or `far`.
func _ray_to_capsule(from: Vector2, dir: Vector2, far: float, a: Vector2, b: Vector2, rad: float) -> float:
	var best := far
	var n := (b - a).orthogonal().normalized() * rad
	for off in [n, -n]:
		var hit: Variant = Geometry2D.segment_intersects_segment(from, from + dir * far, a + off, b + off)
		if hit != null:
			best = minf(best, from.distance_to(hit))
	for c in [a, b]:
		var m: Vector2 = from - c
		var bq := m.dot(dir)
		var cq := m.dot(m) - rad * rad
		if cq <= 0.0:
			return 0.0
		var disc := bq * bq - cq
		if disc >= 0.0:
			var t := -bq - sqrt(disc)
			if t >= 0.0:
				best = minf(best, t)
	return best

func _make_star_bar() -> Control:
	star_bar = Control.new()
	star_bar.custom_minimum_size = Vector2(560, 104)
	star_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_bar.draw.connect(_draw_star_bar)
	star_bar.visible = false
	return star_bar

func _draw_star_bar() -> void:
	if not rules.get("campaign", false):
		return
	var c := star_bar
	var font := c.get_theme_default_font()
	var w := c.size.x
	var boss := Levels.rank_of(level_id) == "boss"
	var have := Levels.stars_for(level_id, score, elapsed_seconds, true)
	if not boss and not cleared:
		have = 0
	# Stars so far, then the next one.
	var head := "★".repeat(have) + "☆".repeat(3 - have)
	var nxt := Levels.next_star_text(level_id, score, elapsed_seconds)
	var line := head + ("     " + tr("Next: %s") % nxt if nxt != "" else "")
	if boss:
		line = nxt  # nothing is won until the bosses are dead: just the deadline you are on
	var fs := 26
	var lw := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(font, Vector2((w - lw) / 2.0, 30), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HomeKit.GOLD)
	# The bar: track, fill, a thin line at each mark, ★★★ at the end.
	var bar := Rect2(Vector2(20, 52), Vector2(w - 40, 18))
	var sb := Levels.star_bar(level_id, score, elapsed_seconds)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.1)
	track.border_color = Color(1, 1, 1, 0.35)
	track.set_border_width_all(1)
	track.set_corner_radius_all(9)
	c.draw_style_box(track, bar)
	var f := float(sb.fill)
	if f > 0.0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = HomeKit.GOLD
		fill.set_corner_radius_all(9)
		c.draw_style_box(fill, Rect2(bar.position, Vector2(maxf(18.0, bar.size.x * f), bar.size.y)))
	# Boss levels: the bar is the time left and drains; ★★★ while it is past the line.
	var tags := ["★", "★★"] if not boss else ["★★"]
	var marks: Array = sb.marks
	for i in marks.size():
		var x := bar.position.x + bar.size.x * float(marks[i])
		c.draw_line(Vector2(x, bar.position.y - 6), Vector2(x, bar.end.y + 6), Color(1, 1, 1, 0.9), 2.0)
		var t: String = tags[i] if i < tags.size() else ""
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		c.draw_string(font, Vector2(x - tw / 2.0, bar.end.y + 26), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HomeKit.GOLD)
	var end := "★★★"
	if boss:
		c.draw_string(font, Vector2(bar.position.x, bar.end.y + 26), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HomeKit.GOLD)
	var ew := font.get_string_size(end, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	c.draw_string(font, Vector2(bar.end.x - ew, bar.end.y + 26), end, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HomeKit.GOLD)

## The level's wall ring (see `walls`), or none.
func _build_walls() -> void:
	walls = []
	wall_pieces = []
	if str(rules.get("walls", "")) != "ring":
		return
	var u: float = Core.U
	var c := arena_size / 2.0
	var rx := arena_size.x * WALL_RING
	var ry := arena_size.y * WALL_RING
	var h := WALL_HALF * u
	var gap := deg_to_rad(WALL_GAP)
	var steps := 6
	for k in 8:
		var a0 := k * TAU / 8.0 + gap / 2.0
		var a1 := (k + 1) * TAU / 8.0 - gap / 2.0
		var mid := PackedVector2Array()
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in steps + 1:
			var a := lerpf(a0, a1, float(i) / steps)
			var d := Vector2(cos(a), sin(a))
			mid.append(c + Vector2(d.x * rx, d.y * ry))
			outer.append(c + Vector2(d.x * (rx + h), d.y * (ry + h)))
			inner.append(c + Vector2(d.x * (rx - h), d.y * (ry - h)))
		for i in steps:
			walls.append([mid[i], mid[i + 1]])
		inner.reverse()
		outer.append_array(inner)
		wall_pieces.append(outer)

func _in_wall(p: Vector2, r: float) -> bool:
	for w in walls:
		if Geometry2D.get_closest_point_to_segment(p, w[0], w[1]).distance_to(p) <= r + WALL_HALF * Core.U:
			return true
	return false

## Pushes a circle out of every wall piece it overlaps.
func _out_of_walls(p: Vector2, r: float) -> Vector2:
	var m := r + WALL_HALF * Core.U
	for w in walls:
		var q := Geometry2D.get_closest_point_to_segment(p, w[0], w[1])
		var off := p - q
		var d := off.length()
		if d >= m:
			continue
		if d > 0.001:
			p = q + off / d * m
		else:
			p = q + ((w[1] - w[0]) as Vector2).orthogonal().normalized() * m
	return p

## The Watcher's beams for this frame, cut at the first tombstone. A beam
## that would have reached you but for a tombstone counts as dodged.
func _update_beams() -> void:
	beams.clear()
	var u: float = Core.U
	for b in bosses:
		if b.kind != "watcher":
			continue
		var dirs := Bosses.beam_dirs(b)
		var on := Bosses.beam_on(b)
		var half := Bosses.beam_half(b)
		var bid := int(b.get("beam_id", 0))
		for d in dirs:
			var dir: Vector2 = d
			var from: Vector2 = b.pos + dir * Bosses.WATCHER_EYE * float(b.get("scale", 1.0)) * u
			var far := (arena_size.length() + 4.0 * u)
			var length := _ray_to_cover(from, dir, far)
			beams.append({"from": from, "to": from + dir * length, "on": on, "half": half, "boss": b, "locked": Bosses.beam_locked(b)})
			if on and length < far:
				# Shaded: you are in its path, but behind the tombstone.
				var along := (player_pos - from).dot(dir)
				var off := absf((player_pos - from).cross(dir))
				if along > length and off <= half + PLAYER_RADIUS * u:
					b.shade_id = bid
		if not on and bid > 0 and int(b.get("shade_id", 0)) == bid and int(b.get("counted_id", 0)) != bid:
			b.counted_id = bid
			run.beams_blocked = int(run.get("beams_blocked", 0)) + 1
			_popup(player_pos + Vector2(0, -1.6) * u, tr("Hidden!"), Color(0.7, 0.85, 1.0), 24)

func _beam_hits_player() -> bool:
	var pr := PLAYER_RADIUS * Core.U * 0.8
	for bm in beams:
		if not bm.on:
			continue
		var q := Geometry2D.get_closest_point_to_segment(player_pos, bm.from, bm.to)
		if q.distance_to(player_pos) <= float(bm.half) + pr:
			var b: Dictionary = bm.boss
			b.counted_id = int(b.get("beam_id", 0))  # it got you: not a dodge
			return true
	return false

## Close calls: an enemy or a shot passing within GRAZE_MARGIN of you,
## counted once each.
func _count_grazes() -> void:
	var u: float = Core.U
	var reach := (PLAYER_RADIUS + GRAZE_MARGIN) * u
	var n := 0
	for e in enemies:
		if e.warm > 0.0 or e.type in Core.GATES or e.get("grazed", false):
			continue
		var d: float = (e.pos as Vector2).distance_to(player_pos)
		if d <= Core.radius_e(e) + reach:
			e.grazed = true
			n += 1
	for b in ebullets:
		if b.get("grazed", false):
			continue
		if (b.pos as Vector2).distance_to(player_pos) <= float(b.get("r", 0.25)) * u + reach:
			b.grazed = true
			n += 1
	if n > 0:
		run.grazes = int(run.get("grazes", 0)) + n

## Smart bomb: a shockwave wipes out every enemy on screen. No points or
## geoms for those -- it's an escape, not a farm. Bosses only take a dent.
func _on_bomb_pressed() -> void:
	if not game_active or game_over or ending >= 0.0 or bombs <= 0 or respawn_t > 0.0:
		return
	bombs -= 1
	for e in enemies:
		_spark_burst(e.pos, Core.color_of(e.type), 5, 1.4)
	enemies.clear()
	ebullets.clear()
	for b in bosses:
		Bosses.damage(b, 40, player_pos, 16.0 * Core.U)
		_spark_burst(b.pos, Bosses.color_of(b), 20, 1.4)
	_check_bosses_dead()
	shockwave_t = 0.0
	bomb_pos = player_pos
	spawn_timer = maxf(spawn_timer, 1.2)
	arena_canvas.shock(player_pos, 1.0)
	shake = 1.2
	overlay.flash(Color(0.6, 0.85, 1.0) if Core.classic else Color(1.0, 0.35, 0.4), 0.45)
	_sfx("bomb", 3.0, 1.0, 0)
	SoundLib.play(self, "scifi/low_frequency_explosion", -5.0)
	_update_hud()

func _on_player_hit() -> void:
	var u: float = Core.U
	if int(rules.lives) > 0:
		lives -= 1
	deaths += 1
	_spark_burst(player_pos, Color(0.8, 0.95, 1.0), 70, 1.8)
	_spark_burst(player_pos, Color(1.0, 0.6, 0.3), 40, 1.2)
	arena_canvas.shock(player_pos, 0.8)
	shake = 1.3
	overlay.hurt()
	_sfx("death", 3.0, 1.0, 0)
	SoundLib.play(self, "scifi/explosion_crunch", -6.0)
	# Everything on screen goes with the ship (no points), like the original.
	for e in enemies:
		_spark_burst(e.pos, Core.color_of(e.type), 4, 1.2)
	enemies = enemies.filter(func(e): return e.type in Core.GATES and not rules.gun)
	bullets.clear()
	ebullets.clear()
	crystals.clear()
	mines.clear()
	multiplier = 1
	mult_t = MULT_HOLD
	mult_drain_from = 0
	geom_chain = 0
	gate_combo = 0
	if sounds:
		sounds.reset_calm()  # the screen is empty again: back to calm music
		sounds.silence_loops()
	if int(rules.lives) > 0 and lives <= 0:
		_end_game(cleared)
		return
	respawn_t = RESPAWN_TIME
	spawn_timer = RESPAWN_TIME + 1.0

func _respawn() -> void:
	var u: float = Core.U
	# Back in the middle -- or, with a boss about, as far from it as possible.
	var p := arena_size / 2.0
	for b in bosses:
		var away: Vector2 = arena_size - (b.pos as Vector2)
		p = away.clamp(Vector2(4, 4) * u, arena_size - Vector2(4, 4) * u)
	player_pos = p
	player_prev = p
	invuln_timer = INVULN_TIME
	beep_step = 99
	_release_sticks()
	_sfx("respawn", -2.0)
	arena_canvas.pulse(p, -300.0, 6.0 * u)

# ---------- King ----------

func _update_zones(delta: float) -> void:
	var u: float = Core.U
	king_zone = -1
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		if z.active:
			z.left = float(z.left) - delta
			z.r = lerpf(1.3, KING_ZONE_R, clampf(float(z.left) / KING_ZONE_LIFE, 0.0, 1.0))
			if float(z.left) <= 0.0:
				zones.remove_at(i)
				_sfx("zone_off", -2.0)
				continue
		else:
			z.idle = float(z.idle) - delta
			if float(z.idle) <= 0.0:
				zones.remove_at(i)
				continue
	if respawn_t <= 0.0:
		var zi := Core.in_zone(player_pos, zones)
		if zi >= 0:
			if not zones[zi].active:
				zones[zi].active = true
				zones[zi].left = KING_ZONE_LIFE
				_sfx("zone_on", -2.0)
			king_zone = zi
	zone_t -= delta
	if zones.size() < KING_ZONES and zone_t <= 0.0:
		zone_t = 2.0
		var p := Core.spawn_point(arena_size, player_pos, 6.0, 14.0).clamp(Vector2(4, 4) * u, arena_size - Vector2(4, 4) * u)
		zones.append({"pos": p, "r": KING_ZONE_R, "active": false, "left": KING_ZONE_LIFE, "life": KING_ZONE_LIFE, "idle": 18.0})

# ---------- goals, endings ----------

func _check_goal() -> void:
	if ending >= 0.0 or not game_active:
		return
	var t: int = int(rules.time)
	if t > 0 and not cleared:
		var left := float(t) - elapsed_seconds
		if left <= 10.0 and int(ceil(left)) != tick_shown and left > 0.0:
			tick_shown = int(ceil(left))
			_sfx("tick", -2.0, 1.0 + (10.0 - left) * 0.03, 0)
		if left <= 0.0:
			if rules.campaign and str(rules.goal) == "survive":
				_on_clock_survived()
			else:
				_end_game(false)  # Time Attack is over
			return
	match str(rules.goal):
		"kills":
			if kills >= int(rules.n) and not cleared:
				# Campaign: the goal is met, the mission goes on (owner,
				# 2026-11-25) -- cleared and banked, then overtime like a
				# survive level until 🏁 Finish or the last life.
				if rules.campaign:
					_on_clock_survived(tr("LEVEL CLEARED!"))
				else:
					_end_game(true)
		"score":
			# A score level is cleared at its ★ points, then goes on for ★★ / ★★★.
			if rules.campaign and not cleared and score >= int(rules.stars[0]):
				_on_clock_survived(tr("LEVEL CLEARED!"))
		"boss":
			var rush_left: bool = not (rules.get("rush", []) as Array).is_empty() and (rush_index < (rules.rush as Array).size() or rush_t >= 0.0)
			if bosses.is_empty() and boss_events_left <= 0 and not rush_left:
				# Campaign boss levels end on the last kill; the stars are how fast.
				run.kill_t = elapsed_seconds
				_end_game(true)

## A campaign level's clock ran out with you still flying: it is cleared
## (banked now, so closing the app keeps it), and the swarm keeps coming --
## every point still counts toward the stars (owner, 2026-10-07).
func _on_clock_survived(title: String = "") -> void:
	cleared = true
	run.clear_t = elapsed_seconds
	overlay.flash(Color(1.0, 0.85, 0.4), 0.4)
	_sfx("level_clear", 0.0, 1.0, 0)
	var more := tr("Keep going: more points, more stars") if str(rules.goal) == "score" else tr("Keep going: the longer you last, the more stars")
	_show_banner((title if title != "" else tr("SURVIVED!")) + "\n" + more, Color(1, 0.9, 0.4), 3.5)
	finish_button.visible = true
	var data := Campaign.load_progress()
	Campaign.record(data, level_id, hardcore, maxi(1, Levels.stars_for(level_id, score, elapsed_seconds)), score)

## Seconds past a cleared level's clock (0 before).
func _overtime() -> float:
	return maxf(0.0, elapsed_seconds - float(run.get("clear_t", 0.0))) if cleared else 0.0

## Every boss of a campaign level is beaten: whatever that opens (a classic
## mode, the first familiar) is announced at once.
func _on_level_bosses_beaten() -> void:
	var data := Campaign.load_progress()
	var opened := Campaign.beat_boss_level(data, level_id)
	var lines: PackedStringArray = []
	for m in opened.modes:
		lines.append(tr("🔓 New mode: %s") % (Levels.MODE_ICONS[m] + " " + tr(str(Levels.CLASSIC[m].title))))
	for k in opened.familiars:
		lines.append(tr("🔓 New familiar: %s") % tr(str(Drones.LABELS[k])))
	if not lines.is_empty():
		_sfx("extra_life", 0.0, 1.0, 0)
		_show_banner("\n".join(lines), Color(0.5, 1.0, 0.6), 3.5)

func _on_finish_pressed() -> void:
	if cleared and game_active and ending < 0.0:
		_end_game(true)

## The game is over: won (a level cleared, Boss Rush beaten, or simply the
## end of a classic game) or lost. A short pause, then the result card.
func _end_game(success: bool) -> void:
	if ending >= 0.0:
		return
	won = success
	ending = 1.6
	finish_button.visible = false
	SaveUtil.delete(SAVE_PATH)
	if sounds:
		sounds.stop_music(2.0)
		sounds.silence_loops()
	if success:
		for e in enemies:
			_spark_burst(e.pos, Core.color_of(e.type), 6, 1.2)
		enemies.clear()
		ebullets.clear()
		arena_canvas.shock(player_pos, 0.6)
		if rules.campaign or mode == "bossrush":
			_show_banner(tr("LEVEL COMPLETE!") if rules.campaign else tr("BOSS RUSH CLEARED!"), Color(1, 0.9, 0.4))
	elif rules.campaign:
		_sfx("level_fail", 0.0, 1.0, 0)

func _show_result() -> void:
	game_active = false
	game_over = true
	for c in result_box.get_children():
		c.queue_free()
	var title := ""
	var color := HomeKit.CYAN
	var lines: Array = []
	var record := false
	if info:
		info.add("Games played")
		if bosses_beaten > 0:
			info.add("Bosses defeated", bosses_beaten)
		if gates_passed > 0:
			info.add("Seals broken", gates_passed)
		info.high("Highest multiplier", peak_mult)
		if mode == "evolved":
			info.high("Longest time survived", elapsed_seconds)
		_record_moves()
	if rules.campaign:
		var data := Campaign.load_progress()
		# Every campaign score goes to the familiar that flew it, won or lost.
		Campaign.add_points(data, score, drone_kind)
		var best := int((data["hbest" if hardcore else "best"] as Dictionary).get(str(level_id), 0))
		if won:
			var secs := float(run.get("kill_t", elapsed_seconds))
			var stars := maxi(1, Levels.stars_for(level_id, score, secs, true))
			Campaign.record(data, level_id, hardcore, stars, score)
			title = tr("Level complete!")
			color = HomeKit.GOLD
			lines.append("★".repeat(stars) + "☆".repeat(3 - stars))
			if Levels.rank_of(level_id) == "boss":
				lines.append(tr("Bosses down in %s") % Levels.clock(secs))
			if stars < 3:
				var nxt := Levels.next_star_text(level_id, score, secs)
				if nxt != "":
					lines.append(tr("Next: %s") % nxt)
			if cleared and Levels.rank_of(level_id) == "time":
				lines.append(tr("Overtime: +%s") % _format_time(_overtime()))
			if info:
				info.high("Campaign stars", Campaign.total_stars(data, false))
				info.high("Cursed stars", Campaign.total_stars(data, true))
				info.high("Familiars unlocked", Campaign.drones_open(data))
				info.add("Levels cleared")
				if deaths == 0:
					info.add("Flawless levels")
				info.celebrate("Level complete!")
			else:
				_sfx("level_clear")
		else:
			title = tr("Out of lives")
			color = HomeKit.PINK
			if str(rules.goal) == "survive":
				lines.append(tr("Survive the clock to clear the level"))
			elif str(rules.goal) == "score":
				lines.append(tr("Score %s to clear the level") % _num(int(rules.stars[0])))
		# What this run opened: modes (a boss beaten) and familiars (stars).
		for m in Levels.MODE_ORDER:
			if Campaign.mode_open(data, m) and not m in run.get("modes_before", []):
				lines.append(tr("🔓 New mode: %s") % (Levels.MODE_ICONS[m] + " " + tr(str(Levels.CLASSIC[m].title))))
		for k in Campaign.open_familiars(data):
			if not k in run.get("fams_before", []):
				lines.append(tr("🔓 New familiar: %s") % tr(str(Drones.LABELS[k])))
		if drone_kind != "":
			lines.append(tr("+%s points for %s") % [_num(score), tr(str(Drones.LABELS[drone_kind]))])
		lines.push_front(tr("Level %d · %s") % [level_id, tr(str(rules.name))])
		lines.append(tr("Score: %s") % _num(score))
		if best > 0 and best > score:
			lines.append(tr("Best: %s") % _num(best))
	else:
		title = tr("BOSS RUSH CLEARED!") if (mode == "bossrush" and won) else tr("Game Over")
		color = HomeKit.GOLD if won else HomeKit.PINK
		lines.append(tr(str(rules.title)))
		lines.append(tr("Score: %s") % _num(score))
		lines.append(tr("Time: %s") % _format_time(elapsed_seconds) + "   ·   " + tr("Best multiplier: ×%d") % peak_mult)
		if info:
			if mode == "bossrush" and won:
				info.add("Boss Rush clears")
			# A score of 0 (e.g. Unarmed without a seal) is no record to cheer.
			record = score > 0 and info.best(str(rules.stat), score)
			var best_now := int(info.get_stat(str(rules.stat), score))
			if record:
				lines.append(tr("New best!"))
			elif best_now > 0:
				lines.append(tr("Best: %s") % _num(best_now))
		if not record:
			_sfx("level_fail" if not won else "level_clear", -3.0)
	var t := HomeKit.label(title, 40, color, false, true)
	t.add_theme_color_override("font_outline_color", Color(color, 0.45))
	t.add_theme_constant_override("outline_size", 8)
	result_box.add_child(t)
	for l in lines:
		# Only the row of stars itself is drawn big.
		var big: bool = str(l) != "" and str(l).replace("★", "").replace("☆", "") == ""
		result_box.add_child(HomeKit.label(str(l), 46 if big else 24, HomeKit.GOLD if big else HomeKit.WHITE, true, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	result_box.add_child(row)
	if rules.campaign:
		var data2 := Campaign.load_progress()
		if won and level_id < Levels.count() and Campaign.is_open(data2, level_id + 1, hardcore):
			row.add_child(_result_button("Next ▶", HomeKit.LIME, _start_level.bind(level_id + 1, hardcore, Campaign.chosen_drone(data2))))
		var boxed_next: bool = row.get_child_count() > 0       # §19f: only the main action keeps its box
		var retry := _result_button("Retry", HomeKit.CYAN, _restart_current)
		if boxed_next:
			HomeKit.bare_button(retry, HomeKit.CYAN)
		row.add_child(retry)
		var lv := _result_button("🗺 Levels", HomeKit.GOLD, _open_campaign.bind(hardcore))
		HomeKit.bare_button(lv, HomeKit.GOLD)
		row.add_child(lv)
	else:
		# Wide enough that "Play Again" (ES "Jugar de nuevo") stays on one line once GameInfo docks
		# the card and shrinks it to 3/4.
		var again := _result_button("Play Again", HomeKit.LIME, _restart_current, 290.0)
		again.autowrap_mode = TextServer.AUTOWRAP_OFF   # smaller letters before a second line (§9.8a frame)
		again.clip_text = true
		again.set_meta("fit", true)
		row.add_child(again)
	var home_b := _result_button("🏠 Home", HomeKit.PURPLE, _go_home)
	HomeKit.bare_button(home_b, HomeKit.PURPLE)
	row.add_child(home_b)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	result_dialog.visible = true
	_bare_peek_soon()
	# The card fades in and rises with a little bounce.
	result_dialog.modulate.a = 0.0
	var card := result_box.get_parent() as Control
	var rtw := result_dialog.create_tween().set_parallel()
	rtw.tween_property(result_dialog, "modulate:a", 1.0, 0.3)
	if card:
		card.pivot_offset = card.size / 2.0
		card.scale = Vector2(0.85, 0.85)
		rtw.tween_property(card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## GameInfo (app side) adds a flat "See board" button to the card a moment later; its theme box is never
## drawn, but give it an empty one so nothing can frame it (§19f).
func _bare_peek_soon() -> void:
	if not result_box.child_entered_tree.is_connected(_on_result_child):
		result_box.child_entered_tree.connect(_on_result_child)

func _on_result_child(c: Node) -> void:
	if c is Button and (c as Button).flat:
		_bare_peek.call_deferred()

func _bare_peek() -> void:
	if result_box == null:
		return
	for c in result_box.get_children():
		if c is Button and (c as Button).flat:
			HomeKit.bare_button(c, Color(0.75, 0.85, 1.0))

## This run's moves, for the achievements (owner, 2026-10-07: badges for
## special manoeuvres -- seals flown through, near misses, chain blasts...).
## Only what happened is written, so the stats card isn't full of zeros.
func _record_moves() -> void:
	var highs := {"Most seals in one run": gates_passed, "Longest seal chain": int(run.get("best_combo", 0)),
		"Most close calls in one run": int(run.get("grazes", 0)), "Biggest chain reaction": int(run.get("best_chain", 0)),
		"Biggest black hole broken": int(run.get("biggest_well", 0)),
		"Most beams dodged behind cover": int(run.get("beams_blocked", 0)),
		"Most shields broken in one run": int(run.get("shields", 0))}
	for k in highs:
		if int(highs[k]) > 0:
			info.high(k, int(highs[k]))
	if cleared and _overtime() >= 1.0:
		info.high("Longest overtime", _overtime())
	if int(run.get("flawless_bosses", 0)) > 0:
		info.add("Flawless boss kills", int(run.flawless_bosses))

func _result_button(text: String, color: Color, action: Callable, w: float = 150.0) -> Button:
	var b := HomeKit.neon_button(tr(text), color, 24, 62)
	b.custom_minimum_size.x = w
	Fx.squash_on_press(b)
	b.pressed.connect(action)
	return b

# ---------- audio ----------

## Tells the music how crowded it is, and drives the loops (an awake well's
## hum, the skittering of loose protons).
func _update_audio() -> void:
	if sounds == null:
		return
	var u: float = Core.U
	var reach := 24.0 * u
	var crowd := 0.0
	var protons := 0
	var hum := 0.0
	for e in enemies:
		var d: float = (e.pos as Vector2).distance_to(player_pos)
		if d > reach:
			continue
		match e.type:
			"gate", "golden":
				pass
			"mayfly":
				crowd += 0.4
			"well":
				crowd += 2.0
				if e.active:
					hum = maxf(hum, 1.0 - d / (Core.well_range(e) * u * 1.6))
			"snake", "repulsor":
				crowd += 2.0
			"proton":
				crowd += 1.0
				protons += 1
			_:
				crowd += 1.0
	if not bosses.is_empty():
		crowd += 60.0
	sounds.set_intensity(crowd)
	sounds.set_loop("hum", hum * 0.8)
	sounds.set_loop("skitter", minf(1.0, protons / 10.0) * 0.9)

# ---------- camera ----------

func _update_camera(delta: float) -> void:
	var target := player_pos - view_size / 2.0
	var u: float = Core.U
	for ax in 2:
		if arena_size[ax] + 2.0 * u <= view_size[ax]:
			target[ax] = (arena_size[ax] - view_size[ax]) / 2.0
		else:
			target[ax] = clampf(target[ax], -u, arena_size[ax] - view_size[ax] + u)
	cam = cam.lerp(target, clampf(delta * 7.0, 0.0, 1.0))
	var jolt := Vector2.ZERO
	if shake > 0.0:
		jolt = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * shake * 0.45 * u
	arena_canvas.position = -cam + jolt

func _update_hud() -> void:
	score_label.text = _num(score)
	if int(rules.lives) == 0:
		lives_label.text = "♥ ∞"
	else:
		lives_label.text = "♥ %d" % lives
	combo_label.text = "×%d" % multiplier
	# The wear-off clock: the bar under the multiplier empties; it dims and blinks near the end.
	var left := clampf(mult_t / MULT_HOLD, 0.0, 1.0) if multiplier > 1 else 1.0
	mult_bar.visible = multiplier > 1
	mult_bar.size = Vector2(maxf(0.0, (combo_label.size.x - 24.0) * left), 4.0)
	mult_bar.position = Vector2(12.0, combo_label.size.y - 6.0)
	mult_bar.color = Color(0.4, 1.0, 0.55).lerp(Color(1.0, 0.4, 0.35), 1.0 - left)
	var warn := multiplier > 1 and mult_t < 1.5
	combo_label.modulate.a = (0.55 + 0.45 * absf(sin(elapsed_seconds * 9.0))) if warn else 1.0
	# The multiplier punches when it climbs; the score breathes on big gains.
	if multiplier > _shown_combo and _shown_combo >= 0:
		Fx.pop(combo_label, 0.45, 0.4)
	if _shown_score >= 0 and score - _shown_score >= 1000:
		Fx.pop(score_label, 0.12, 0.3)
	_shown_combo = multiplier
	_shown_score = score
	bomb_button.text = ("💣\n×%d" if size.x >= size.y else "💣 ×%d") % bombs
	bomb_button.disabled = bombs <= 0
	var bomb_available: bool = int(rules.bombs) > 0 or int(rules.bomb_every) > 0 or bombs > 0
	bomb_button.visible = bomb_available and touch_pad == null
	bombs_label.text = "💣 %d" % bombs
	bombs_label.visible = bomb_available and touch_pad != null
	if touch_pad != null:
		if bomb_available != _pad_bomb_shown:
			_pad_bomb_shown = bomb_available
			touch_pad.set_hidden("a", not bomb_available)
		touch_pad.set_state("a", {"sub": "×%d" % bombs, "enabled": bombs > 0})
	var g := ""
	if str(rules.goal) == "kills":
		g = tr("Kills %d/%d") % [mini(kills, int(rules.n)), int(rules.n)]
		if cleared and int(rules.time) <= 0:
			g = "✔ +" + _format_time(_overtime())
	if int(rules.time) > 0:
		var clock := ("✔ +" + _format_time(_overtime())) if cleared else ("⏱ " + _format_time(float(rules.time) - elapsed_seconds))
		if cleared and rules.campaign:
			clock = "✔ " + Levels.clock(elapsed_seconds)  # the time marks count the whole run
		g = clock if g == "" else g + "  " + clock
	if rules.campaign:
		# The next star: points, time or how fast the bosses die (Levels "rank").
		if str(rules.goal) == "boss":
			g = "⏱ " + Levels.clock(elapsed_seconds)
		var nxt := Levels.next_star_text(level_id, score, elapsed_seconds)
		var star := nxt if nxt != "" else "★★★ ✔"
		g = star if g == "" else g + "  " + star
	if rules.king:
		g = (tr("🕯 Fire!") if king_zone >= 0 else tr("🕯 Find a circle")) + ("  " + g if g != "" else "")
	goal_label.text = g
	goal_label.visible = g != ""

static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

func _show_banner(text: String, color: Color, hold: float = 2.0) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", color)
	banner.add_theme_color_override("font_outline_color", Color(color, 0.5))
	banner.modulate.a = 1.0
	banner.visible = true
	if _banner_tw and _banner_tw.is_valid():
		_banner_tw.kill()
	_banner_tw = banner.create_tween()
	banner.pivot_offset = banner.size / 2.0
	banner.scale = Vector2(1.35, 1.35)
	_banner_tw.tween_property(banner, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_interval(hold)
	_banner_tw.tween_property(banner, "modulate:a", 0.0, 0.8)

# ---------- UI construction ----------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())

	sounds = Sounds.new()
	add_child(sounds)

	_build_game_screen()

	joystick_canvas = JoystickCanvas.new()
	joystick_canvas.game = self
	add_child(joystick_canvas)
	_add_pad()

	_build_result_dialog()

	campaign = Campaign.new()
	campaign.visible = false
	campaign.play_level.connect(_on_campaign_play)
	campaign.closed.connect(_on_campaign_closed)
	add_child(campaign)

	_build_rotate_hint()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
		_move_renamed_stats()
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

## Stats saved under the names from before the re-theme move to the new ones
## (the higher value wins; counters add up), so no record is lost.
func _move_renamed_stats() -> void:
	if not ("stats" in info) or not info.has_method("_save"):
		return
	var stats: Dictionary = info.stats
	var moved := false
	for old in HELP.RENAMED_STATS:
		if not stats.has(old):
			continue
		var new_key: String = HELP.RENAMED_STATS[old]
		var v: float = float(stats[old])
		if old == "Gates exploded":
			stats[new_key] = int(stats.get(new_key, 0)) + int(v)
		else:
			stats[new_key] = maxf(float(stats.get(new_key, v)), v)
		stats.erase(old)
		moved = true
	# Badges earned under an old name ("<stat>_<tier>") move too, or the
	# same badge would unlock again under the new name and count twice.
	var ach = stats.get("_ach")
	if typeof(ach) == TYPE_DICTIONARY:
		for id in ach.keys():
			for old in HELP.RENAMED_STATS:
				var prefix: String = old + "_"
				if str(id).begins_with(prefix) and str(id).substr(prefix.length()).is_valid_int():
					var new_id: String = HELP.RENAMED_STATS[old] + "_" + str(id).substr(prefix.length())
					if not ach.has(new_id):
						ach[new_id] = ach[id]
					ach.erase(id)
					moved = true
	if moved:
		info._save()

func _build_rotate_hint() -> void:
	rotate_hint = ColorRect.new()
	rotate_hint.color = Color(0.04, 0.04, 0.07, 0.96)
	rotate_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	rotate_hint.mouse_filter = Control.MOUSE_FILTER_STOP
	rotate_hint.visible = false
	add_child(rotate_hint)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	rotate_hint.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	var icon := Label.new()
	icon.text = "⟳"
	icon.add_theme_font_size_override("font_size", 52)
	icon.add_theme_color_override("font_color", Color(0.3, 1.0, 1.0))
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(icon)

	var label := Label.new()
	label.text = tr("Rotate your device to landscape")
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color(1, 1, 1))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)

func _build_game_screen() -> void:
	game_screen = Control.new()
	game_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	game_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_screen.visible = false
	add_child(game_screen)

	view_clip = Control.new()
	view_clip.clip_contents = true
	view_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_screen.add_child(view_clip)

	backdrop = Fx.Backdrop.new()
	backdrop.game = self
	backdrop.classic = Core.classic
	backdrop.set_classic(Core.classic)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_clip.add_child(backdrop)

	arena_canvas = ArenaCanvas.new()
	arena_canvas.game = self
	view_clip.add_child(arena_canvas)
	glow = Fx.Glow.new()
	glow.game = self
	glow.classic = Core.classic
	arena_canvas.add_child(glow)

	overlay = Fx.Overlay.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_clip.add_child(overlay)

	banner = Label.new()
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 40)
	banner.add_theme_constant_override("outline_size", 10)
	banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	game_screen.add_child(banner)

	# The minimap (owner 2026-12-14: "i dont think that's necessary"): kept, hidden, never drawn.
	minimap = Control.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(_draw_minimap)
	minimap.visible = false
	game_screen.add_child(minimap)

	boss_bar = Control.new()
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.draw.connect(_draw_boss_bar)
	game_screen.add_child(boss_bar)

	# The HUD's glass strip (2026-12-14 overhaul): the top bar sits on it.
	hud_plate = Fx.HudPlate.new()
	hud_plate.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud_plate.offset_bottom = HUD_H
	game_screen.add_child(hud_plate)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 8)
	top_margin.add_theme_constant_override("margin_left", 12)
	top_margin.add_theme_constant_override("margin_right", 12)
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_screen.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_bar)

	pause_button = _neon_button("⏸ " + tr("Pause"), Color(0.3, 1.0, 1.0))
	HomeKit.bare_button(pause_button, Color(0.3, 1.0, 1.0))   # §19f: no box in the play HUD (audit 2026-12-22)
	pause_button.add_theme_color_override("font_color", Color(0.6, 1.0, 1.0))
	pause_button.add_theme_constant_override("outline_size", 6)
	pause_button.pressed.connect(_on_pause_pressed)
	top_bar.add_child(pause_button)
	# Overtime only: end a cleared level now and bank its stars.
	finish_button = _neon_button("🏁 " + tr("Finish"), Color(1.0, 0.85, 0.35))
	finish_button.pressed.connect(_on_finish_pressed)
	finish_button.visible = false
	top_bar.add_child(finish_button)

	score_label = _stat_label("0")
	score_label.add_theme_font_size_override("font_size", 32)
	score_label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.85))
	lives_label = _stat_label("♥ 3")
	lives_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.55))
	bombs_label = _stat_label("💣 3")
	bombs_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.6))
	combo_label = _stat_label("×1")
	combo_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.55))
	mult_bar = ColorRect.new()
	mult_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combo_label.add_child(mult_bar)
	goal_label = _stat_label("")
	goal_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	for l in [score_label, lives_label, bombs_label, combo_label, goal_label]:
		l.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER  # chips hug their text
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top_bar.add_child(l)

	# Bomb: a tall bar down the right edge (a wide one along the bottom on a
	# portrait screen), where the right thumb already is (owner, 2026-10-06:
	# top right was too far from the thumbs).
	bomb_button = _bomb_bar()
	bomb_button.pressed.connect(_on_bomb_pressed)
	bomb_button.set_meta("sfx", "")
	game_screen.add_child(bomb_button)
	var drawer_gap := Control.new()  # keeps Bomb clear of the ⚙ tab
	drawer_gap.custom_minimum_size = Vector2(40, 0)
	top_bar.add_child(drawer_gap)

## The shared Pad: twin floating sticks + a Bomb button in the middle of the bottom edge.
func _add_pad() -> void:
	if not ResourceLoader.exists(PAD_PATH) or not ResourceLoader.exists(PAD_LAYOUTS_PATH):
		return
	var Layouts = load(PAD_LAYOUTS_PATH)
	touch_pad = load(PAD_PATH).new()
	# Apps built before the twin-stick Pad (v0.39.0 and older) have a Pad without custom_layout: it would
	# show stick + 4 buttons and no aim stick, so you couldn't shoot. Keep the game's own sticks there.
	if not ("custom_layout" in touch_pad and "prefs_override" in touch_pad):
		touch_pad.free()
		touch_pad = null
		return
	touch_pad.custom_layout = Layouts.variant("dual_stick", ["a", "b", "pause", "info"],
		[{"type": "button", "id": "a", "side": "center", "off": [0, 120], "r": 52, "label": "💣"}], "neon_blast")
	touch_pad.prefs_override = {"floating": true}
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(touch_pad)
	touch_pad.set_state("a", {"draw": _draw_bomb_icon, "tint": Color(1.0, 0.3, 0.38)})
	touch_pad.button_pressed.connect(_on_pad_button)
	bomb_button.visible = false

func _on_pad_button(id: String) -> void:
	if id == "a":
		_on_bomb_pressed()

## A round bomb with a fuse, drawn in code (the Bomb button's icon on the Pad).
func _draw_bomb_icon(ci: CanvasItem, c: Vector2, r: float, a: float) -> void:
	var k := r / 40.0
	ci.draw_circle(c + Vector2(-2, 6) * k, 18.0 * k, Color(0.12, 0.12, 0.16, a))
	ci.draw_arc(c + Vector2(-2, 6) * k, 18.0 * k, 0.0, TAU, 24, Color(1.0, 0.42, 0.5, a), 2.5, true)
	ci.draw_circle(c + Vector2(-8, 0) * k, 5.0 * k, Color(1, 1, 1, 0.25 * a))
	ci.draw_polyline(PackedVector2Array([c + Vector2(6, -8) * k, c + Vector2(12, -16) * k, c + Vector2(18, -14) * k]), Color(0.9, 0.8, 0.5, a), 3.0, true)
	ci.draw_circle(c + Vector2(19, -15) * k, 4.0 * k, Color(1.0, 0.75, 0.2, a))

## The view, the minimap and the banner follow the screen's size.
func _layout() -> void:
	if game_screen == null:
		return
	view_rect = Rect2(Vector2(0, HUD_H), Vector2(size.x, maxf(100.0, size.y - HUD_H)))
	view_size = view_rect.size
	view_clip.position = view_rect.position
	view_clip.size = view_rect.size
	banner.position = Vector2(view_rect.position.x + 40, view_rect.position.y + view_rect.size.y * 0.22)
	banner.size = Vector2(view_rect.size.x - 80, 120)
	# Top left, under the Pause button: the bottom of the screen is the thumbs'.
	var mw := clampf(size.x * 0.13, 100.0, 170.0)
	var aspect := arena_size.y / maxf(arena_size.x, 1.0)
	minimap.size = Vector2(mw, mw * aspect)
	minimap.position = Vector2(12.0, HUD_H + 8.0)
	boss_bar.position = Vector2(size.x * 0.25, HUD_H + 6)
	boss_bar.size = Vector2(size.x * 0.5, 34)
	if size.x >= size.y:
		bomb_button.position = Vector2(size.x - BOMB_BAR - 6.0, HUD_H + 10.0)
		bomb_button.size = Vector2(BOMB_BAR, size.y - HUD_H - 20.0)
	else:
		bomb_button.position = Vector2(10.0, size.y - BOMB_BAR - 6.0)
		bomb_button.size = Vector2(size.x - 20.0, BOMB_BAR)

## The bomb bar: see-through so the arena shows under it, a red neon rim.
func _bomb_bar() -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 28)
	var red := Color(1.0, 0.22, 0.32)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(red, 0.32) if state == "pressed" else Color(0.08, 0.02, 0.04, 0.28)
		sb.set_border_width_all(2)
		sb.border_color = Color(red, 0.3) if state == "disabled" else Color(red, 0.85)
		sb.set_corner_radius_all(14)
		sb.shadow_color = Color(red, 0.0 if state == "disabled" else 0.3)
		sb.shadow_size = 6
		b.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(1.0, 0.85, 0.87))
	b.add_theme_color_override("font_disabled_color", Color(red, 0.4))
	return b

## A dark button with a bright neon rim, readable over the arena.
func _neon_button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(120, 52)
	b.add_theme_font_size_override("font_size", 24)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.06, 0.12, 0.9) if state != "pressed" else Color(color, 0.3)
		sb.set_border_width_all(2)
		sb.border_color = color if state != "disabled" else Color(color, 0.3)
		sb.set_corner_radius_all(10)
		sb.shadow_color = Color(color, 0.35)
		sb.shadow_size = 6 if state != "disabled" else 0
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		b.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, color.lightened(0.3))
	b.add_theme_color_override("font_disabled_color", Color(color, 0.35))
	Fx.squash_on_press(b)
	return b

func _stat_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	# A dark glass chip behind each number (2026-12-14 overhaul): reads over any arena colour.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.12, 0.7)
	sb.border_color = Color(1, 1, 1, 0.1)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	# l.add_theme_stylebox_override("normal", sb)
	# §19f (audit 2026-12-22): the chips were five boxes in the play HUD; the numbers stand bare, the dark
	# outline above keeps them readable over any arena colour. Same margins, so nothing moves.
	var bare := StyleBoxEmpty.new()
	bare.content_margin_left = sb.content_margin_left
	bare.content_margin_right = sb.content_margin_right
	bare.content_margin_top = sb.content_margin_top
	bare.content_margin_bottom = sb.content_margin_bottom
	l.add_theme_stylebox_override("normal", bare)
	return l

func _build_result_dialog() -> void:
	result_dialog = ColorRect.new()
	(result_dialog as ColorRect).color = Color(0, 0, 0, 0.72)
	result_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_dialog.visible = false
	add_child(result_dialog)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_dialog.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	# Glass card with a neon rim and glow (look pass 2026-11-25).
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.03, 0.09, 0.94)
	psb.set_border_width_all(2)
	psb.border_color = Color(0.35, 0.9, 1.0, 0.8)
	psb.set_corner_radius_all(18)
	psb.shadow_color = Color(0.3, 0.8, 1.0, 0.3)
	psb.shadow_size = 18
	psb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)
	result_box = VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 10)
	panel.add_child(result_box)

## The overview map: the whole arena, the view, the ship, enemies, bosses.
func _draw_minimap() -> void:
	if not game_active or arena_size.x <= view_size.x + 2.0 * Core.U and arena_size.y <= view_size.y + 2.0 * Core.U:
		return
	var s: Vector2 = minimap.size
	var k := s.x / arena_size.x
	minimap.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.03, 0.08, 0.55))
	minimap.draw_rect(Rect2(Vector2.ZERO, s), Color(arena_canvas.grid_color.lightened(0.3), 0.7), false, 1.5)
	minimap.draw_rect(Rect2(cam * k, view_size * k), Color(1, 1, 1, 0.25), false, 1.0)
	for e in enemies:
		if e.warm > 0.0:
			continue
		minimap.draw_rect(Rect2((e.pos as Vector2) * k - Vector2(1, 1), Vector2(2.5, 2.5)), Color(Core.color_of(e.type), 0.85))
	for z in zones:
		minimap.draw_arc((z.pos as Vector2) * k, float(z.r) * Core.U * k, 0, TAU, 12, Color(1, 0.85, 0.3, 0.8), 1.0)
	for r in blocks:
		minimap.draw_rect(Rect2((r as Rect2).position * k, (r as Rect2).size * k), Color(0.75, 0.8, 0.95, 0.75))
	for b in bosses:
		minimap.draw_circle((b.pos as Vector2) * k, 5.0, Color(Bosses.color_of(b), 0.9))
		for py in b.get("pylons", []):
			if int(py.hp) > 0:
				var c: Vector2 = (py.pos as Vector2) * k
				minimap.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(4, 0), c + Vector2(0, 5), c + Vector2(-4, 0)]), Color(0.6, 0.95, 1.0))
	minimap.draw_circle(player_pos * k, 3.0, Color.WHITE)

func _draw_boss_bar() -> void:
	if bosses.is_empty() or not game_active:
		return
	var s: Vector2 = boss_bar.size
	var hp := 0
	var mx := 0
	var names: PackedStringArray = []
	var col := Color.WHITE
	for b in bosses:
		hp += Bosses.total_hp(b)
		mx += int(b.max_hp)
		names.append(tr(Bosses.name_of(b)))
		col = Bosses.color_of(b)
	var k := float(hp) / maxf(1.0, mx)
	var bar := Rect2(Vector2(0, 18), Vector2(s.x, 12))
	boss_bar.draw_rect(bar, Color(0, 0, 0, 0.6))
	boss_bar.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Color(col, 0.85))
	boss_bar.draw_rect(bar, Color(col.lightened(0.4), 0.9), false, 1.5)
	var font := ThemeDB.fallback_font
	var text := " + ".join(names)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	boss_bar.draw_string_outline(font, Vector2((s.x - w) / 2.0, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.9))
	boss_bar.draw_string(font, Vector2((s.x - w) / 2.0, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col.lightened(0.5))

# ---------- game flow ----------

## A classic mode from Home: a fresh game (any saved one is dropped).
func _start_mode(m: String) -> void:
	SaveUtil.delete(SAVE_PATH)
	mode = m
	level_id = 0
	hardcore = false
	drone_kind = ""
	rules = Levels.classic(m)
	_begin()

## The demo is world 1 and Endless; later levels and the modes their bosses open are the full game.
func _demo_locked(m: String, id: int) -> bool:
	if not HomeKit.demo("geometry_wars"):
		return false
	return id > Levels.demo_last() if m == "campaign" else int(Levels.MODE_UNLOCK.get(m, 0)) > 0

func _start_level(id: int, hard: bool, drone: String) -> void:
	if _demo_locked("campaign", id):
		home.demo_home("geometry_wars")
		return
	SaveUtil.delete(SAVE_PATH)
	mode = "campaign"
	level_id = id
	hardcore = hard
	drone_kind = drone  # Cursed takes your familiar too (2026-12-19; was "" if hard)
	rules = Levels.level(id)
	if hard:
		rules = Levels.cursed(rules)
	_begin()
	var hint := str(rules.hint)
	_show_banner("%s %d · %s\n%s" % [tr("Level"), id, tr(str(rules.name)), Levels.goal_text(rules)] + ("\n" + tr(hint) if hint != "" else ""),
		(rules.grid as Color).lightened(0.4), 4.5 if hint != "" else 2.0)

func _restart_current() -> void:
	if mode == "campaign":
		_start_level(level_id, hardcore, drone_kind)
	elif mode != "":
		_start_mode(mode)

func _begin(fresh: bool = true) -> void:
	_layout()
	if fresh:
		Core.U = view_size.y / VIEW_SQUARES
	var u: float = Core.U
	arena_size = Vector2(float(rules.map[0]), float(rules.map[1])) * u
	_layout()  # the minimap's shape follows the map
	_build_walls()
	if star_bar:
		star_bar.visible = bool(rules.get("campaign", false))
	arena_canvas.grid_color = rules.grid
	arena_canvas.reset_grid()
	if fresh:
		player_pos = arena_size / 2.0
		player_prev = player_pos
		ship_dir = Vector2.RIGHT
		lives = int(rules.lives)
		score = 0
		multiplier = 1
		mult_t = MULT_HOLD
		mult_drain_from = 0
		peak_mult = 1
		bombs = int(rules.bombs)
		next_bomb_at = int(int(rules.bomb_every) / EXTRA_EASE)
		next_life_at = int(int(rules.life_every) / EXTRA_EASE)
		bombs_given = 0
		lives_given = 0
		elapsed_seconds = 0.0
		kills = 0
		gates_passed = 0
		geoms_got = 0
		bosses_beaten = 0
		deaths = 0
		enemies = []
		bullets = []
		ebullets = []
		crystals = []
		mines = []
		zones = []
		bosses = []
		ev_next = []
		for ev in rules.events:
			ev_next.append(float(ev[0]))
		boss_events_left = 0
		for ev in rules.events:
			if str(ev[2]) == "boss":
				boss_events_left += 1
		rush_index = 0
		rush_t = -1.0
		cleared = false
		blocks = []
		run = {}
		if rules.campaign:
			var cd := Campaign.load_progress()
			run.fams_before = Campaign.open_familiars(cd)
			run.modes_before = Levels.MODE_ORDER.filter(func(m): return Campaign.mode_open(cd, m))
		gate_t = 1.5
		wave_t = 3.0
		zone_t = 0.0
		spawn_timer = 0.6
		next_entity_id = 1
	particles = []
	lights = []
	popups = []
	rays = []
	beams = []
	blast_depth = 0
	drones = []
	ship_up = Campaign.ship_up(Campaign.load_progress()) if bool(rules.get("campaign", false)) else {}
	sentries = []
	sentry_t = float(ShipUp.SENTRY_EVERY[ShipUp.lv(ship_up, "sentry")]) * 0.5
	flare = {}
	flare_t = 3.0
	if drone_kind != "":
		var up: Dictionary = Campaign.fam_of(Campaign.load_progress(), drone_kind).up
		drones.append(Drones.make(drone_kind, player_pos, up))
	invuln_timer = INVULN_TIME
	respawn_t = 0.0
	beep_step = 99
	fire_cooldown_timer = 0.0
	shockwave_t = -1.0
	gate_combo = 0
	geom_chain = 0
	king_zone = -1
	ending = -1.0
	won = false
	tick_shown = -1
	shake = 0.0
	_release_sticks()
	cam = player_pos - view_size / 2.0
	_update_camera(1.0)
	if fresh and overlay:
		overlay.open_in()  # the arena opens out of black
	game_active = true
	game_over = false
	finish_button.visible = cleared
	result_dialog.visible = false
	campaign.visible = false
	game_screen.visible = true
	if sounds:
		sounds.silence_loops()
		sounds.start_music()
		sounds.play("level_start", -3.0, 1.0, 0)
	_update_hud()

func _on_pause_pressed() -> void:
	if not game_active or game_over:
		return
	home.pause()

func _go_home() -> void:
	home.go_home()

func _open_campaign(hard: bool = false) -> void:
	game_active = false
	game_over = false
	result_dialog.visible = false
	game_screen.visible = false
	if sounds:
		sounds.stop_music(0.8)
		sounds.silence_loops()
	if home.is_home_visible():
		home.hide_home()
	campaign.open(hard)

func _on_campaign_play(id: int, hard: bool, drone: String) -> void:
	_start_level(id, hard, drone)

func _on_campaign_closed() -> void:
	home.go_home()  # reloads, so modes a boss just opened show on the Landing

# ---------- save / load ----------

## Everything needed to carry on, as a var_to_str() blob (it keeps Vector2s
## and nested arrays exact, which JSON wouldn't).
func _save_game() -> void:
	if not game_active or game_over or ending >= 0.0:
		return
	var state := {
		"mode": mode, "level": level_id, "hardcore": hardcore, "drone": drone_kind, "U": Core.U,
		"player": player_pos, "lives": lives, "score": score, "multiplier": multiplier, "peak": peak_mult, "mult_t": mult_t,
		"bombs": bombs, "next_bomb_at": next_bomb_at, "next_life_at": next_life_at,
		"bombs_given": bombs_given, "lives_given": lives_given,
		"elapsed": elapsed_seconds, "kills": kills, "gates": gates_passed, "geoms": geoms_got,
		"bosses_beaten": bosses_beaten, "enemies": enemies, "mines": mines, "zones": zones, "bosses": bosses,
		"ev_next": ev_next.map(func(x): return -1.0 if is_inf(float(x)) else x),
		"boss_events_left": boss_events_left, "rush_index": rush_index, "rush_t": rush_t,
		"gate_t": gate_t, "wave_t": wave_t, "next_id": next_entity_id,
		"cleared": cleared, "run": run, "blocks": blocks, "deaths": deaths,
	}
	SaveUtil.write(SAVE_PATH, {"v": SAVE_VERSION, "camp": Levels.count(), "mode": mode, "level": level_id, "score": score, "blob": var_to_str(state)})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary):
		return ""
	var what := ""
	if str(d.get("mode", "")) == "campaign":
		var lid := int(d.get("level", 1))
		if int(d.get("camp", 40)) == 40:
			lid = int(Levels.OLD_TO_NEW.get(lid, lid))
		what = tr("Level %d") % lid
	elif Levels.CLASSIC.has(str(d.get("mode", ""))):
		what = tr(str(Levels.CLASSIC[str(d.mode)].title))
	return (what + " · " if what != "" else "") + tr("Score: %s") % _num(int(d.get("score", 0)))

func _resume_saved() -> void:
	if not _load_saved_game():
		_start_mode("evolved")

func _load_saved_game() -> bool:
	var d = SaveUtil.read(SAVE_PATH)
	if not (d is Dictionary) or not d.has("blob") or int(d.get("v", 0)) < SAVE_VERSION:
		return false  # nothing, or a save from before the bosses changed
	var s = str_to_var(str(d.blob))
	if not (s is Dictionary):
		return false
	if _demo_locked(str(s.mode), int(s.level)):
		home.show_home()
		home.open_full("geometry_wars", home._demo_opened)
		return true
	mode = str(s.mode)
	level_id = int(s.level)
	hardcore = bool(s.hardcore)
	drone_kind = str(s.drone)
	if mode == "campaign":
		if int(d.get("camp", 40)) == 40:
			level_id = int(Levels.OLD_TO_NEW.get(level_id, 0))  # a run saved in the 40-level campaign
		if level_id < 1 or level_id > Levels.count():
			return false
		rules = Levels.level(level_id)
		if hardcore:
			rules = Levels.cursed(rules)
	elif Levels.CLASSIC.has(mode):
		rules = Levels.classic(mode)
	else:
		return false
	Core.U = float(s.U)
	player_pos = s.player
	player_prev = player_pos
	ship_dir = Vector2.RIGHT
	lives = int(s.lives)
	score = int(s.score)
	multiplier = int(s.multiplier)
	mult_t = float(s.get("mult_t", MULT_HOLD))
	mult_drain_from = 0
	peak_mult = int(s.peak)
	bombs = int(s.bombs)
	next_bomb_at = int(s.next_bomb_at)
	next_life_at = int(s.next_life_at)
	bombs_given = int(s.get("bombs_given", 0))
	lives_given = int(s.get("lives_given", 0))
	elapsed_seconds = float(s.elapsed)
	kills = int(s.kills)
	gates_passed = int(s.gates)
	geoms_got = int(s.geoms)
	bosses_beaten = int(s.bosses_beaten)
	enemies = s.enemies
	mines = s.mines
	zones = s.zones
	bosses = s.bosses
	ev_next = (s.ev_next as Array).map(func(x): return INF if float(x) < 0.0 else float(x))
	while ev_next.size() < (rules.events as Array).size():
		ev_next.append(INF)
	boss_events_left = int(s.boss_events_left)
	rush_index = int(s.rush_index)
	rush_t = float(s.rush_t)
	gate_t = float(s.gate_t)
	wave_t = float(s.wave_t)
	next_entity_id = int(s.next_id)
	cleared = bool(s.get("cleared", false))
	run = s.get("run", {}) if s.get("run") is Dictionary else {}
	blocks = s.get("blocks", []) if s.get("blocks") is Array else []
	deaths = int(s.get("deaths", 0))
	bullets = []
	ebullets = []
	crystals = []
	spawn_timer = 1.0
	_begin(false)
	return true

# ---------- Home screen (home_kit.gd) ----------

## The Landing's ⚙ Options -> Look, re-skinned in place: Classic = the
## original neon geometry (darts, shapes, yellow geoms), Voodoo = pins,
## spirits and souls; the demon-skull ship flies in both.
func _set_skin(skin: String) -> void:
	Core.classic = skin != "voodoo"
	if arena_canvas:
		arena_canvas.classic = Core.classic
		arena_canvas.queue_redraw()
	if backdrop:
		backdrop.set_classic(Core.classic)
	if glow:
		glow.classic = Core.classic
	if hud_plate:
		hud_plate.set_color(Color(0.3, 0.85, 1.0) if Core.classic else Color(1.0, 0.3, 0.45))

func _build_home() -> void:
	home = HomeKit.new({
		# Carousel standard since 2026-12-14 (geometry_wars_carousel.gd; owner: "sleek, lean, easy to understand").
		# Was: Menu style (docs/MENU_STYLES.md): S8 Diagonal Split; colours complementary cyan/red.
		# "landing": "split",
		# "landing_style": MenuStyles,
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_font": "res://games/geometry_wars/title.ttf",
		"title_colors": [Color("30e0ff"), Color("ff3355")],
		"landing_colors": [Color("050a1a"), Color("1a0614")],
		"menu_color": Color("30e0ff"),
		"landing_art": true,
		# Redesigned pause (STANDARDS §6): the old 9-button grid ran off the
		# bottom of a landscape phone (600 px tall view; audit 2026-12-12).
		"pause": "carousel",
		# Owner 2026-12-18: no boxes in the pause menu, and your stars so far with
		# a bar to the next one (campaign only).
		"pause_plain": true,
		"pause_top": _make_star_bar,
		"help": HELP,
		"info": info,
		"play_look": "hud", "play_color": Color("ff2bd6"),  # STANDARDS §9.8a
		"accent": HomeKit.CYAN,
		"subtitle": "A neon voodoo shooter. Break the swarm with a storm of pins.",
		"logo": _draw_home_logo,
		"art": "res://games/geometry_wars/landing_bg.jpg",
		"modes": _home_modes(),
		"save_path": SAVE_PATH,
		"resume": _resume_saved,
		"resume_text": _resume_text,
		"restart": _restart_current,
		"helps": [{"text": "❤ Extra life", "how": "Gives you one more life, right now.", "action": _help_life}],
		"board_note": "Your best Endless score.",
	})
	campaign.kit = home
	add_child(home)

## Endless and the Campaign, then every classic mode a campaign boss has
## opened (owner, 2026-10-07: only those two at first). The Landing is
## rebuilt each time the scene loads, and leaving the campaign map reloads
## it, so a mode shows up as soon as its boss is beaten.
const MODE_BUTTONS := {
	"deadline": {"text": "⏱ Time Attack", "sub": "3 minutes"},
	"pacifism": {"text": "✋ Unarmed", "sub": "No pins: break seals"},
	"waves": {"text": "🐃 Stampede", "sub": "Walls of darts"},
	"king": {"text": "🕯 Sanctuary", "sub": "Shoot from the circles"},
	"claustro": {"text": "⚰ Coffin", "sub": "A tiny box"},
	"bossrush": {"text": "☠ Boss Rush", "sub": "Every boss"},
}

## Since the carousel menus (2026-12-14) every mode is listed with a "key"; the menu shows the ones a
## boss has not opened yet as locked doors (geometry_wars_carousel.gd) instead of hiding them.
func _home_modes() -> Array:
	var modes: Array = [
		{"key": "evolved", "text": "💀  Endless", "sub": "3 lives, bombs, the full swarm", "action": _start_mode.bind("evolved")},
		{"key": "campaign", "text": "🗺  Campaign", "sub": "Beat bosses to unlock modes", "action": _open_campaign.bind(false), "color": HomeKit.GOLD},
	]
	var n := 0
	for m in Levels.MODE_ORDER:
		var b: Dictionary = (MODE_BUTTONS[m] as Dictionary).duplicate()
		b.key = m
		b.row = 1 + n / 3
		b.action = _start_mode.bind(m)
		modes.append(b)
		n += 1
	return modes

## The Landing's logo: the ship, the owner's demon skull, drawn as in their
## picture -- mouth down, horns up -- with its flame rising between the horns.
func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 190.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y * 0.58)
	var k := h * 0.46
	# Ship data: x = forward (the mouth), y = the ship's left; mouth down here.
	var to_screen := func(v: Vector2) -> Vector2: return ctr + Vector2(-v.y, v.x) * k
	var root: Vector2 = to_screen.call(Ship.FLAME_ROOT)
	for layer in 3:
		var f: float = [1.0, 0.72, 0.42][layer]
		var col: Color = [Color(1.0, 0.12, 0.22, 0.3), Color(1.0, 0.3, 0.35, 0.75), Color(1.0, 0.92, 0.9, 0.95)][layer]
		var pts := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			pts.append(root + Vector2(k * 0.2 * f * sin(PI * (0.15 + 0.85 * t)), -k * 0.75 * f * t))
		for i in range(7, 0, -1):
			var t := i / 8.0
			pts.append(root + Vector2(-k * 0.2 * f * sin(PI * (0.15 + 0.85 * t)), -k * 0.75 * f * t))
		c.draw_colored_polygon(pts, col)
	var body := PackedVector2Array()
	for v in Ship.OUTLINE:
		body.append(to_screen.call(v))
	if Geometry2D.triangulate_polygon(body).size() > 0:
		c.draw_colored_polygon(body, Color(0.03, 0.05, 0.09, 0.95))
	for slit in Ship.SLITS:
		var sp := PackedVector2Array()
		for v in slit:
			sp.append(to_screen.call(v))
		if Geometry2D.triangulate_polygon(sp).size() > 0:
			c.draw_colored_polygon(sp, Color(1.0, 0.2, 0.3, 0.95))
	HomeKit.glow_polyline(c, body, Color(0.7, 0.95, 1.0), 2.0, true)

# ---------- helps (STANDARDS §17) ----------

## ❤ help: one more life (not in modes without lives, nor above the most you can hold).
func _help_life() -> bool:
	if not game_active or game_over or int(rules.get("lives", 0)) <= 0 or lives >= MAX_LIVES:
		return false
	lives += 1
	lives_label.text = "♥ %d" % lives
	return true

## Cloud vs device (STANDARDS §18): the copy with more campaign + Cursed stars wins.
func _progress_score(d: Dictionary) -> int:
	var n := 0
	for key in ["stars", "hard"]:
		var st = d.get(key, {})
		if st is Dictionary:
			for k in st:
				n += int(st[k])
	return n

func _exit_tree() -> void:
	IntroFilm.note_exit(get_tree(), "geometry_wars")

# ---------------------------------------------------------------- hub.py boxes (tools/box_steps.json)
## Screens for the §19f box count and its pictures. Only tool runs call these (throwaway user folder).
func review_map() -> void:
	_open_campaign(false)
	var d: Dictionary = campaign.data
	d.beaten[str(campaign.Levels.first_boss())] = true
	for i in range(1, 73):
		d.stars[str(i)] = 3
	campaign.refresh()

func review_card() -> void:
	campaign._close_card()
	campaign._show_card(5)

func review_familiars() -> void:
	campaign._close_card()
	campaign._show_upgrades()

func review_ship() -> void:
	campaign._close_card()
	campaign._show_ship()

func review_cursed() -> void:
	campaign._close_card()
	_open_campaign(true)
	campaign._show_card(1)

func review_play() -> void:
	campaign._close_card()
	_start_mode("evolved")
	home.hide_home()
	get_tree().paused = false

func review_result() -> void:
	get_tree().paused = false
	score = 12340
	_show_result()

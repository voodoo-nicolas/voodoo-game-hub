extends "res://scripts/games/runner2/runner2_map.gd"

## The sector in 3D (owner 2026-12-13: "recreate it so you're flying on a space ship", two views:
## from inside the ship or from outside). It is the sector map's own flight (runner2_map.gd: the
## same course, autopilot, docking, gate, fuel and mid-flight events, all through engine.fly()),
## shown as real space: the sector's star or black hole, its worlds as planets with a ring station
## above each, the gate, drifting rocks, and your ship from its hull tier.
## Map pixels are metres here (x stays x, the map's y is z); the ship climbs over a planet's dome
## instead of flying through it, so a docked ship sits on top of its world next to the station.
## Flying by hand: the stick turns the ship and pushes it forward (pull back = brake). 🔭 still
## opens the flat sector chart (the parent's drawing) to pick a far world.
## Views: outside (a chase camera) or cockpit (the camera in the nose, the canopy and dashboard
## drawn over the picture); `cockpit` is set by the game (🎥, the Pad's Y, key V).
## Plan step 6 (owner 2026-12-16, "do the space step"):
##  - every world has a station of its own shape beside it (the shape follows the port's floor plan in
##    runner2_levels.gd WORLD_PORT), big enough to fly round, with a lit docking bay;
##  - docking is an approach: the ship glides in to the bay over DOCK_SECS (A again skips it), then
##    `arrived` fires as before;
##  - asteroid fields and drifting wrecks (runner2_sites.gd): near one, `site_changed` fires and
##    start_work() cuts ore / strips the wreck over a few seconds (`site_done`; the game pays out);
##  - other ships fly the lanes between the worlds, alone and in convoys. A convoy belongs to the
##    faction of the world it set out from: fly up to its freighter by hand (CONVOY_REACH) and the
##    engine's convoy card opens (escort / raid; runner2_engine.gd "convoys and blockades");
##  - a blockade (engine.blockade()): warships of the other bloc circle a world; crossing their line
##    (BLOCKADE_LINE outside the world's rim) opens the engine's blockade card, on autopilot too.

const Space = preload("res://scripts/games/runner2/runner2_space.gd")
const Sites = preload("res://scripts/games/runner2/runner2_sites.gd")
const Levels = preload("res://scripts/games/runner2/runner2_levels.gd")

signal site_changed(site: Dictionary)   # a field or wreck in reach ({} = none)
signal site_done(site: Dictionary)      # the work on it finished
signal work_started
signal docking_started

const TURN := 1.9              # radians per second at full stick
const RADAR_RANGE := 520.0     # map px from the scope's centre to its rim
const DOCK_SECS := 3.0         # the docking approach
const STATION := 13.0          # a station's size in metres (the ship is 3 to 6)
const CONVOY_REACH := 24.0     # map px from a convoy's freighter
const BLOCKADE_LINE := 44.0    # map px outside a world's radius (docking range is 26)
const TRAFFIC_MODELS := ["Dispatcher", "Challenger", "Spaceship2", "Zenith", "Omen"]

const HUM_IDLE := -30.0        # dB: the engine heard under the music when drifting
const HUM_FULL := -17.0        # at full throttle
var cockpit := false
var _vp: SubViewport
var _space: Node3D = null      # everything of the current sector
var _cam3: Camera3D = null
var _ship_root: Node3D = null
var _ship_body: Node3D = null
var _flames: Array = []
var _dust: MultiMeshInstance3D = null
var _over: Control = null
var _bodies: Array = []        # [map pos, visual radius]: planets and hazards the ship climbs over
var _planets := {}             # world id -> {"node", "r", "spin"}
var _gate: Node3D = null
var _built_sector := ""
var _ship_sig := ""
var _throttle := 0.0
var _bank := 0.0
var _alt := 0.0
var _pitch := 0.0
var _vis_h := -PI / 2.0        # the heading the ship model shows (turns smoothly)
var _cam_h := -PI / 2.0
var _hum: AudioStreamPlayer = null   # the engine: a low loop, louder and higher with speed
var _hum_off := 0.0             # what the player's own volume setting adds
var _speed := 0.0              # map px per second, for the dust and the gauge
var _ship_len := 3.4
var site_open := Callable()    # set by the game: site -> bool (ore left today / wreck not stripped)
var sites: Array = []          # this sector's fields and wrecks (runner2_sites.gd)
var near_site := {}
var _site_nodes := {}          # site id -> {"node", "glow"}
var _docking := ""             # the world being approached
var _dock_t := 0.0
var _dock_from := Vector2.ZERO
var _work := {}                # {"site", "t", "dur"}: cutting ore / stripping a wreck
var _work_beam: MeshInstance3D = null
var _traffic: Array = []       # {node, from, to, k, speed, off}
var _convoy_near := ""         # the convoy the ship is beside (so its card opens once per visit)
var _blk := {}                 # the blockade shown (engine.blockade())
var _blk_ships: Array = []
var _blk_inside := false       # the ship is inside the line
var _blk_check := 0.0

func _ready() -> void:
	super._ready()
	_vp = Space.viewport(self)
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	_vis_h = _heading
	_cam_h = _heading
	_build_sector()
	var lib = load("res://scripts/games/runner2/sound_lib.gd")
	if lib != null:
		_hum = lib.loop(self, "scifi/space_engine_low", HUM_IDLE)
		_hum_off = _hum.volume_db - HUM_IDLE if _hum.stream != null else 0.0
		_hum.stream_paused = true

# ---------------------------------------------------------------- building the sector

func _build_sector() -> void:
	if _space != null and is_instance_valid(_space):
		_space.queue_free()
	_built_sector = engine.sector
	_space = Node3D.new()
	_vp.add_child(_space)
	_space.add_child(Space.environment(engine.sector))
	_bodies = []
	_planets = {}
	var mood: Dictionary = Space.MOODS.get(engine.sector, Space.MOODS.cradle_reach)
	var has_sun := false
	for h in D.SECTORS[engine.sector].hazards:
		var hp := Vector2(float(h.pos[0]), float(h.pos[1]))
		var body: Node3D
		var vr := float(h.r) * 0.5
		if str(h.kind) == "sun":
			body = Space.sun(vr, mood.light)
			has_sun = true
		else:
			vr = float(h.r) * 0.42
			body = Space.black_hole(vr, Color(1.0, 0.62, 0.30) if has_sun else Color(0.45, 0.95, 0.90))
		body.position = Space.to3(hp)
		_space.add_child(body)
		_bodies.append([hp, vr])
	if not has_sun:
		var dl := DirectionalLight3D.new()
		dl.light_color = mood.light
		dl.light_energy = 1.1
		dl.rotation_degrees = Vector3(-35, 40, 0)
		_space.add_child(dl)
	for w in engine.worlds_in(engine.sector):
		var wd: Dictionary = D.WORLDS[w]
		var wp: Vector2 = engine.pos_of(w)
		var r := float(wd.r) * 0.9
		var ball := Space.planet(str(wd.view), r, float(hash(w) % 1000) / 37.0)
		ball.position = Space.to3(wp)
		_space.add_child(ball)
		var st := _station(str(Levels.WORLD_PORT.get(w, ["hall"])[0]), STATION, _world_color(w))
		# beside the top of its world, far enough out that the ship can fly round it
		st.position = Space.to3(wp, 1.0, r + 9.0) + Vector3(STATION * 1.5, 0, -STATION * 1.2)
		_space.add_child(st)
		_planets[w] = {"node": ball, "r": r, "station": st}
		_bodies.append([wp, r])
	var gp: Vector2 = engine.gate_pos()
	_gate = Space.gate(15.0)
	_gate.position = Space.to3(gp, 1.0, 2.0)
	var inward: Vector2 = _msize() / 2.0 - gp
	_gate.rotation.y = Space.yaw_of(inward.angle())
	_space.add_child(_gate)
	# drifting rocks above and below the lanes (scenery: nothing to hit)
	var m := _msize()
	_space.add_child(Space.rocks(150, 11 + hash(engine.sector) % 50, func(_i: int, rng: RandomNumberGenerator) -> Transform3D:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var at := Vector3(rng.randf_range(-200.0, m.x + 200.0), side * rng.randf_range(16.0, 70.0), rng.randf_range(-200.0, m.y + 200.0))
		return Space.rock_xform(rng, at, rng.randf_range(0.8, 4.5))))
	_build_sites()
	_build_traffic()
	_blk = {}
	_blk_ships = []
	_blk_check = 0.0
	_work = {}
	_docking = ""
	_work_beam = Space.beam(Color(1.0, 0.75, 0.3))
	_space.add_child(_work_beam)
	_dust = Space.dust()
	_space.add_child(_dust)
	_cam3 = Camera3D.new()
	_cam3.far = 5000.0
	_cam3.near = 0.1
	_space.add_child(_cam3)
	_cam3.current = true
	_ship_root = null
	_ship_sig = ""
	_build_ship()
	_alt = _dome(engine.ship_pos)

func _world_color(w: String) -> Color:
	if w == engine.loc:
		return UI.c("go")
	if engine.port_closed(w):
		return UI.c("bad")
	return UI.c("accent")

func _sig() -> String:
	return "%s:%s:%s:%s:%d:%s" % [Space.player_key(engine), engine.flags.get("paint", ""), engine.flags.get("paint_on", true),
		engine.ghost_core(), engine.sockets("engines"), engine.flags.get("r2_paint", "")]

func _build_ship() -> void:
	if _ship_root != null and is_instance_valid(_ship_root):
		_ship_root.queue_free()
	_ship_sig = _sig()
	_ship_len = float(Space.PLAYER_LENGTH[Space.player_key(engine)])
	_ship_root = Node3D.new()
	_space.add_child(_ship_root)
	_ship_body = Node3D.new()
	_ship_root.add_child(_ship_body)
	_ship_body.add_child(Space.player_ship(engine))
	_flames = []
	var n: int = clampi(engine.sockets("engines"), 1, 3)
	for i in n:
		var f := Space.flame(_ship_len * 0.05)
		f.position = Vector3((i - (n - 1) / 2.0) * _ship_len * 0.16, 0.0, _ship_len * 0.46)
		_ship_body.add_child(f)
		_flames.append(f)

## How high the ship rides at a map point: over the dome of any planet or star under it.
func _dome(p: Vector2) -> float:
	var y := 0.0
	for b in _bodies:
		var r: float = b[1]
		var wide := r * 1.3 + 8.0
		var d: float = p.distance_to(b[0])
		if d < wide:
			y = maxf(y, (r + 4.5) * sqrt(1.0 - (d / wide) * (d / wide)))
	return y

# ---------------------------------------------------------------- flying

func toggle_overview() -> void:
	overview = not overview
	_vp.get_parent().visible = not overview
	_over.visible = not overview
	queue_redraw()

func set_cockpit(on: bool) -> void:
	cockpit = on

func _process(delta: float) -> void:
	_clock += delta
	if engine == null:
		return
	if _built_sector != engine.sector:
		_build_sector()
	elif _ship_sig != _sig():
		_build_ship()
	var before: Vector2 = engine.ship_pos
	if _docking != "":
		_dock_step(delta)
	elif not hold and is_visible_in_tree() and engine.encounter.is_empty():
		if not _work.is_empty():
			_work_step(delta)
		else:
			_fly_step(delta)
	else:
		_throttle = lerpf(_throttle, 0.0, clampf(delta * 4.0, 0.0, 1.0))
		_moving = false
	_speed = lerpf(_speed, engine.ship_pos.distance_to(before) / maxf(delta, 0.001), clampf(delta * 6.0, 0.0, 1.0))
	if _hum != null and _hum.stream != null:
		var on: bool = is_visible_in_tree() and not hold and not get_tree().paused
		_hum.stream_paused = not on
		if on:
			var k: float = clampf(_speed / maxf(engine.hand_speed(), 1.0), 0.0, 1.0)
			_hum.volume_db = lerpf(_hum.volume_db, _hum_off + lerpf(HUM_IDLE, HUM_FULL, k), clampf(delta * 5.0, 0.0, 1.0))
			_hum.pitch_scale = lerpf(_hum.pitch_scale, lerpf(0.8, 1.2, k), clampf(delta * 5.0, 0.0, 1.0))
	_sync(delta)
	if overview:
		queue_redraw()
	else:
		_over.queue_redraw()

func _stick() -> Vector2:
	if pad != null and is_instance_valid(pad) and pad.visible:
		return pad.get_vector("move")
	if InputMap.has_action("pad_move_left"):
		return Input.get_vector("pad_move_left", "pad_move_right", "pad_move_up", "pad_move_down")
	return Vector2.ZERO

func _fly_step(delta: float) -> void:
	var move := _stick()
	var step := Vector2.ZERO
	var want_bank := 0.0
	if move.length() > 0.15:
		# by hand: the stick turns the nose and pushes the ship on; pulling back brakes
		target = ""
		_heading = wrapf(_heading + move.x * TURN * delta, -PI, PI)
		want_bank = -move.x
		var thr := clampf(move.length(), 0.0, 1.0) * (1.0 - smoothstep(0.2, 0.8, move.y))
		_throttle = lerpf(_throttle, thr, clampf(delta * 3.0, 0.0, 1.0))
		step = Vector2.from_angle(_heading) * engine.hand_speed() * _throttle * delta
	elif target != "":
		var goal: Vector2 = engine.pos_of(target)
		var to: Vector2 = goal - engine.ship_pos
		var stop_at := float(D.WORLDS[target].r) * 0.6
		_throttle = lerpf(_throttle, 0.8, clampf(delta * 2.0, 0.0, 1.0))
		if to.length() <= stop_at + _auto_speed * delta:
			_fly(to, delta)
			_arrive(target)
			return
		step = to.normalized() * _auto_speed * delta
	else:
		# hands off: the ship coasts to a stop
		_throttle = lerpf(_throttle, 0.0, clampf(delta * 2.5, 0.0, 1.0))
		if _throttle > 0.04 and engine.loc == "":
			step = Vector2.from_angle(_heading) * engine.hand_speed() * _throttle * delta
	_bank = lerpf(_bank, want_bank, clampf(delta * 4.0, 0.0, 1.0))
	_moving = step.length() > 0.0005
	if not _moving:
		_update_near()
		return
	if engine.loc != "":
		engine.launch()
	var by_hand := target == ""
	var h := _heading
	_fly(step, delta)
	if by_hand:
		_heading = h           # at the map's edge the nose stays where the pilot points it
	_update_near()

## Put the 3D ship and camera where the engine says the ship is.
func _sync(delta: float) -> void:
	if _ship_root == null or not is_instance_valid(_ship_root):
		return
	var k := clampf(delta * 5.0, 0.0, 1.0)
	_vis_h = lerp_angle(_vis_h, _heading, clampf(delta * 3.5, 0.0, 1.0))
	if target != "":
		_bank = lerpf(_bank, clampf(angle_difference(_heading, _vis_h) * 2.0, -1.0, 1.0), k)
	var want_alt := _dome(engine.ship_pos)
	var rise := (want_alt - _alt) * k
	_alt += rise
	_pitch = lerpf(_pitch, clampf(rise / maxf(_speed * delta, 0.05), -0.7, 0.7) if _moving else 0.0, k)
	var pos := Space.to3(engine.ship_pos, 1.0, _alt + sin(_clock * 1.3) * 0.08)
	_ship_root.position = pos
	_ship_root.rotation.y = Space.yaw_of(_vis_h)
	_ship_body.rotation = Vector3(_pitch, 0.0, _bank * 0.6)
	_ship_body.visible = not cockpit
	for f in _flames:
		var burn := clampf(_throttle, 0.0, 1.0)
		(f as Node3D).visible = burn > 0.04
		(f as Node3D).scale = Vector3(0.5 + burn * 0.5, 0.5 + burn * 0.5, burn * _ship_len * 0.45 * (0.85 + 0.15 * sin(_clock * 31.0)) + 0.05)
	var fwd := Vector3(cos(_vis_h), 0.0, sin(_vis_h))
	if cockpit:
		_cam3.fov = 78.0
		_cam3.position = pos + Vector3.UP * _ship_len * 0.10 + fwd * _ship_len * 0.25
		_cam3.rotation = Vector3(_pitch * 0.6, Space.yaw_of(_vis_h), _bank * 0.35)
		_cam_h = _vis_h
	else:
		_cam3.fov = 62.0
		_cam_h = lerp_angle(_cam_h, _vis_h, clampf(delta * 2.6, 0.0, 1.0))
		var back := Vector3(cos(_cam_h), 0.0, sin(_cam_h))
		_cam3.position = pos - back * _ship_len * 3.3 + Vector3.UP * _ship_len * 1.05
		_cam3.look_at(pos + fwd * _ship_len * 2.2 + Vector3.UP * _ship_len * 0.35)
	if _docking != "" and not cockpit:
		# the approach: the camera moves out to the side away from the station and looks at both
		var kd := smoothstep(0.0, 0.35, clampf(_dock_t / DOCK_SECS, 0.0, 1.0))
		var st3: Vector3 = (_planets[_docking].station as Node3D).position
		var away := pos - st3
		away.y = 0.0
		var side_at := pos + away.normalized() * _ship_len * 4.5 + Vector3.UP * _ship_len * 1.6
		_cam3.position = _cam3.position.lerp(side_at, kd)
		_cam3.look_at(pos.lerp(st3, 0.4 * kd) + Vector3.UP * _ship_len * 0.35 * (1.0 - kd))
	for w in _planets:
		(_planets[w].node as Node3D).rotate_y(delta * 0.03)
		var stn: Node3D = _planets[w].station
		stn.get_node("Turn").rotate_y(delta * 0.12)
		# the bay's lamp: slow green pulse; quick while a ship is coming in
		(stn.get_node("Bay") as OmniLight3D).light_energy = 1.2 + (1.4 * absf(sin(_clock * 9.0)) if w == _docking else 0.5 * sin(_clock * 2.0))
	_tick_scenery(delta)
	if _gate != null:
		_gate.get_node("Spin").rotate_z(delta * 0.5)
	Space.update_dust(_dust, _cam3.position, fwd * _speed)

# ---------------------------------------------------------------- picking a world

func _world_at(screen_pos: Vector2) -> String:
	if overview:
		return super._world_at(screen_pos)
	var best := ""
	var best_d := INF
	for w in _planets:
		var c: Vector3 = (_planets[w].node as Node3D).position
		var pr := Space.project(_cam3, c)
		if not pr.ok:
			continue
		var edge: Vector2 = _cam3.unproject_position(c + _cam3.global_transform.basis.x * float(_planets[w].r))
		var reach := maxf(edge.distance_to(pr.at), 46.0)
		var d: float = screen_pos.distance_to(pr.at)
		if d < reach and d < best_d:
			best_d = d
			best = w
	return best

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if overview:
		super._draw()

func _blip(p: Vector2) -> Vector2:
	return ((p - engine.ship_pos).rotated(-_cam_h - PI / 2.0)) / RADAR_RANGE

## Names, brackets, arrows, the scope and (in the cockpit) the canopy, over the 3D picture.
func _draw_over() -> void:
	if _cam3 == null or not is_instance_valid(_cam3) or engine == null:
		return
	var sz := _over.size
	var goals := _goal_worlds()
	var blips := []
	var aim := target if target != "" else selected
	var taken: Array = []          # label boxes already drawn: a farther world's name never sits on a nearer one's
	var order: Array = _planets.keys()
	order.sort_custom(func(a, b): return engine.ship_pos.distance_squared_to(engine.pos_of(a)) < engine.ship_pos.distance_squared_to(engine.pos_of(b)))
	for w in order:
		var col := _world_color(w)
		var r: float = _planets[w].r
		var c: Vector3 = (_planets[w].node as Node3D).position
		blips.append([_blip(engine.pos_of(w)), UI.c("warn") if goals.has(w) else col, 7.0 if w == aim else 5.0])
		var mid := Space.project(_cam3, c)
		var on: bool = mid.ok and Rect2(Vector2.ZERO, sz).grow(40.0).has_point(mid.at)
		var top := {"ok": false, "at": Vector2.ZERO}
		if on:
			var rim: Vector2 = _cam3.unproject_position(c + _cam3.global_transform.basis.x * r)
			var sr := rim.distance_to(mid.at)
			top = {"ok": sr < sz.y * 0.6, "at": mid.at - Vector2(0, minf(sr, sz.y * 0.3) + 30.0)}
			top.at.y = maxf(top.at.y, 78.0)
		if on and top.ok:
			var box := Rect2(top.at - Vector2(90, 16), Vector2(180, 38))
			for tb in taken:
				if (tb as Rect2).intersects(box) and w != aim:
					top.ok = false
			if top.ok:
				taken.append(box)
		if on and top.ok:
			var label := ("★ " if goals.has(w) else "") + UI.world_name(w)
			_text(top.at, label, Color(UI.c("warn") if goals.has(w) else UI.c("text"), 0.95), 16)
			var dist := int(engine.ship_pos.distance_to(engine.pos_of(w)))
			if w != engine.loc and dist > int(r) + 30:
				_text(top.at + Vector2(0, 17), str(dist), Color(UI.c("dim"), 0.9), 13)
		if w == aim or w == near:
			if on:
				var edge: Vector2 = _cam3.unproject_position(c + _cam3.global_transform.basis.x * r)
				Space.brackets(_over, mid.at, maxf(edge.distance_to(mid.at) * 1.08, 26.0), Color(col, 0.9), 2.5)
			elif w == aim:
				var dir: Vector2 = (mid.at - sz / 2.0) if mid.ok else Vector2(_blip(engine.pos_of(w)).x, 0.35)
				var at := Space.edge_arrow(_over, sz, dir, col)
				_text(at + Vector2(0, 30) * (-1.0 if at.y > sz.y * 0.7 else 1.0), UI.world_name(w), col, 15)
	var gate_map: Vector2 = engine.gate_pos()
	blips.append([_blip(gate_map), Color(0.8, 0.6, 1.0), 6.0])
	for sd in sites:
		var open := _site_is_open(sd)
		var scol: Color = (Color(1.0, 0.8, 0.3) if str(sd.kind) == "field" else Color(0.6, 0.9, 1.0)) if open else Color(0.5, 0.5, 0.55)
		blips.append([_blip(sd.pos), scol, 4.0])
		var sdist: float = engine.ship_pos.distance_to(sd.pos)
		if sdist < 420.0:
			var sp3 := Space.project(_cam3, Space.to3(sd.pos, 1.0, 9.0))
			if sp3.ok and Rect2(Vector2.ZERO, sz).grow(-30.0).has_point(sp3.at):
				_text(sp3.at, ("⛏ " + UI.tr_s("Asteroid field")) if str(sd.kind) == "field" else ("🛰 " + UI.tr_s("Wreck")), Color(scol, 0.95), 15)
				if sdist > float(sd.r):
					_text(sp3.at + Vector2(0, 16), str(int(sdist)), Color(UI.c("dim"), 0.9), 12)
	for t in _traffic:
		blips.append([_blip(t.pos), Color(0.7, 0.72, 0.8), 3.0])
		if t.lead and str(t.faction) != "" and engine.ship_pos.distance_to(t.pos) < 260.0:
			var tp := Space.project(_cam3, (t.node as Node3D).position + Vector3.UP * 3.0)
			if tp.ok and Rect2(Vector2.ZERO, sz).grow(-30.0).has_point(tp.at):
				_text(tp.at, "🚚 %s · %s" % [UI.tr_s("Convoy"), UI.faction_name(str(t.faction))], Color(0.85, 0.88, 0.95), 14)
	if not _blk.is_empty():
		for n in _blk_ships:
			var np: Vector3 = (n as Node3D).position
			blips.append([_blip(Vector2(np.x, np.z)), UI.c("bad"), 4.0])
		var bp := Space.project(_cam3, (_planets[_blk.world].node as Node3D).position + Vector3.UP * (float(_planets[_blk.world].r) + 14.0)) if _planets.has(_blk.world) else {"ok": false}
		if bp.ok and Rect2(Vector2.ZERO, sz).grow(-30.0).has_point(bp.at):
			_text(bp.at + Vector2(0, -20), "⛔ %s · %s" % [UI.tr_s("Blockade"), UI.faction_name(str(_blk.by))], UI.c("bad"), 16)
	if _docking != "":
		var kd2 := clampf(_dock_t / DOCK_SECS, 0.0, 1.0)
		_text(Vector2(sz.x / 2.0, 92.0), "⚓ %s · %s" % [UI.tr_s("Docking"), UI.world_name(_docking)], UI.c("go"), 22)
		_over.draw_rect(Rect2(sz.x / 2.0 - 140.0, 104.0, 280.0, 8.0), Color(0, 0, 0, 0.55))
		_over.draw_rect(Rect2(sz.x / 2.0 - 140.0, 104.0, 280.0 * kd2, 8.0), UI.c("go"))
	elif not _work.is_empty():
		var kw := clampf(float(_work.t) / float(_work.dur), 0.0, 1.0)
		_text(Vector2(sz.x / 2.0, 92.0), ("⛏ " + UI.tr_s("Cutting ore")) if str(_work.site.kind) == "field" else ("🛰 " + UI.tr_s("Stripping the wreck")), UI.c("warn"), 22)
		_over.draw_rect(Rect2(sz.x / 2.0 - 140.0, 104.0, 280.0, 8.0), Color(0, 0, 0, 0.55))
		_over.draw_rect(Rect2(sz.x / 2.0 - 140.0, 104.0, 280.0 * kw, 8.0), UI.c("warn"))
	var gp := Space.project(_cam3, _gate.position + Vector3.UP * 19.0)
	if gp.ok:
		_text(gp.at, "⟁ " + UI.tr_s("Gate"), Color(0.85, 0.7, 1.0), 16)
	for h in D.SECTORS[engine.sector].hazards:
		blips.append([_blip(Vector2(float(h.pos[0]), float(h.pos[1]))), UI.c("bad"), 9.0])
	if target != "":
		_text(Vector2(sz.x / 2.0, 92.0), "→ %s · %d s" % [UI.world_name(target), int(ceil(eta()))], UI.c("accent"), 20)
	var rr := sz.y * 0.085
	if cockpit:
		var dy := Space.cockpit(_over, sz, UI.c("accent"), _clock)
		Space.radar(_over, Vector2(sz.x / 2.0, dy - sz.y * 0.10 + rr + 8.0), rr, blips, UI.c("accent"))
		var gw := sz.x * 0.10
		Space.gauge(_over, _font, Vector2(sz.x * 0.385 - gw, dy + sz.y * 0.035), gw, UI.tr_s("Throttle"), _speed / maxf(engine.hand_speed(), 1.0), UI.c("accent"))
		Space.gauge(_over, _font, Vector2(sz.x * 0.615, dy + sz.y * 0.035), gw, UI.tr_s("Fuel"), engine.fuel / maxf(1.0, float(engine.tank())), UI.c("warn"))
		Space.gauge(_over, _font, Vector2(sz.x * 0.615, dy + sz.y * 0.085), gw, UI.tr_s("Hull"), float(engine.hull) / maxf(1.0, float(engine.max_hull())), UI.c("go"))
		var cx := sz / 2.0 + Vector2(0, sz.y * 0.02)
		_over.draw_multiline(PackedVector2Array([cx + Vector2(-16, 0), cx + Vector2(-6, 0), cx + Vector2(6, 0), cx + Vector2(16, 0),
			cx + Vector2(0, -16), cx + Vector2(0, -6), cx + Vector2(0, 6), cx + Vector2(0, 16)]), Color(UI.c("accent"), 0.7), 2.0)
	else:
		Space.radar(_over, Vector2(rr + 18.0, 66.0 + rr + 12.0), rr, blips, UI.c("accent"))

func _text(at: Vector2, text: String, col: Color, fs: int) -> void:
	var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var lp := at - Vector2(tw / 2.0, 0)
	_over.draw_string_outline(_font, lp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
	_over.draw_string(_font, lp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

# ---------------------------------------------------------------- convoys and blockades

func _fly(step: Vector2, secs: float) -> void:
	super._fly(step, secs)
	if not engine.encounter.is_empty() or engine.loc != "":
		return
	# a blockade line, crossed inward
	if not _blk.is_empty():
		var wp: Vector2 = engine.pos_of(_blk.world)
		var inside: bool = engine.ship_pos.distance_to(wp) < float(D.WORLDS[_blk.world].r) + BLOCKADE_LINE
		if inside and not _blk_inside and engine.open_blockade():
			_blk_inside = true
			encounter_opened.emit()
			return
		_blk_inside = inside
	# a convoy's freighter, flown up to by hand
	if target != "":
		return
	var beside := ""
	for t in _traffic:
		if t.lead and str(t.faction) != "" and engine.ship_pos.distance_to(t.pos) < CONVOY_REACH:
			beside = str(t.cid)
			if _convoy_near != beside and engine.open_convoy(str(t.faction), beside):
				_convoy_near = beside
				encounter_opened.emit()
				return
	if beside == "" and _convoy_near != "":
		var far := true
		for t in _traffic:
			if str(t.cid) == _convoy_near and t.lead and engine.ship_pos.distance_to(t.pos) < CONVOY_REACH * 2.0:
				far = false
		if far:
			_convoy_near = ""

## Keep the warships of today's blockade in step with the engine (it changes with the day, and ends
## when the line is broken), and put the ship back outside after "Turn back" or a lost run.
func _tick_blockade(delta: float) -> void:
	_blk_check -= delta
	if _blk_check <= 0.0:
		_blk_check = 0.5
		var b: Dictionary = engine.blockade()
		if str(b.get("key", "")) + str(b.get("world", "")) != str(_blk.get("key", "")) + str(_blk.get("world", "")):
			for n in _blk_ships:
				(n as Node3D).queue_free()
			_blk_ships = []
			_blk = b
			if not b.is_empty():
				var bloc := str(engine.S.FACTIONS[b.by].bloc)
				for i in 5:
					var n := Space.ship("Executioner" if i % 2 == 0 else "Omen", 5.5, [0.95, 1.2, 0.9] if bloc == "outlaw" else [0.55, 1.0, 1.0])
					_space.add_child(n)
					_blk_ships.append(n)
				_blk_inside = engine.ship_pos.distance_to(engine.pos_of(b.world)) < float(D.WORLDS[b.world].r) + BLOCKADE_LINE
	if _blk.is_empty():
		return
	var wp: Vector2 = engine.pos_of(_blk.world)
	var ring := float(D.WORLDS[_blk.world].r) + BLOCKADE_LINE
	for i in _blk_ships.size():
		var a := _clock * 0.07 + TAU * i / _blk_ships.size()
		var p := wp + Vector2.from_angle(a) * ring
		(_blk_ships[i] as Node3D).position = Space.to3(p, 1.0, _dome(p) + 2.0)
		(_blk_ships[i] as Node3D).rotation.y = Space.yaw_of(a + PI / 2.0)
	if engine.flags.has("r2_blk_turn"):
		engine.flags.erase("r2_blk_turn")
		var out: Vector2 = engine.ship_pos - wp
		if out.length() < 1.0:
			out = Vector2.RIGHT
		engine.ship_pos = wp + out.normalized() * (ring + 14.0)
		_heading = out.angle()
		target = ""
		_throttle = 0.0
		_blk_inside = false

# ---------------------------------------------------------------- stations

static func _part(mesh: Mesh, mat: Material, at: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation_degrees = rot
	return mi

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

static func _cyl(top: float, bottom: float, h: float, segs: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	return c

static func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 28
	t.ring_segments = 8
	return t

## A world's station, built from simple shapes. `plan` = the port's floor plan (runner2_levels.gd), so
## the outside matches the inside: hall = one ring, ring = two rings, street = a long spine of modules,
## yard = scaffolding round a half-built hull, citadel = a keep with fins, spire = a needle, camp = a pod
## with two panels. `s` = its size; `col` = the port's colour (windows and lamps). Node "Turn" is the
## part that spins slowly; light "Bay" is the docking bay's lamp (a green frame on the near side).
func _station(plan: String, s: float, col: Color) -> Node3D:
	var n := Node3D.new()
	var turn := Node3D.new()
	turn.name = "Turn"
	n.add_child(turn)
	var hullm := Space._metal(Color(0.55, 0.58, 0.64))
	var dark := Space._metal(Color(0.32, 0.35, 0.42))
	var lit := Space._metal(Color(0.42, 0.45, 0.52), col, 1.5)
	var glow := Space.glow_mat(col, 1.8, false)
	var panel := Space._metal(Color(0.1, 0.16, 0.36), Color(0.1, 0.25, 0.7), 0.35)
	match plan:
		"ring":
			for y in [-0.22, 0.22]:
				turn.add_child(_part(_torus(s * 0.8, s), hullm, Vector3(0, s * y, 0)))
				turn.add_child(_part(_torus(s * 1.0, s * 1.03), glow, Vector3(0, s * y, 0)))
			turn.add_child(_part(_cyl(s * 0.2, s * 0.2, s * 1.3), lit))
			for i in 4:
				turn.add_child(_part(_box(s * 1.7, s * 0.06, s * 0.06), dark, Vector3.ZERO, Vector3(0, i * 45.0, 0)))
		"street":
			turn.add_child(_part(_box(s * 2.6, s * 0.16, s * 0.16), dark))
			for i in 7:
				var side := 1.0 if i % 2 == 0 else -1.0
				turn.add_child(_part(_box(s * 0.3, s * (0.24 + 0.08 * (i % 3)), s * 0.34), lit if i % 3 == 0 else hullm, Vector3(s * (-1.1 + 0.37 * i), s * 0.2 * side, 0)))
			turn.add_child(_part(_box(s * 2.5, s * 0.03, s * 0.03), glow, Vector3(0, 0, s * 0.1)))
			for sx in [-1.0, 1.0]:
				turn.add_child(_part(_box(s * 0.5, s * 0.02, s * 0.9), panel, Vector3(sx * s * 1.05, 0, 0)))
		"yard":
			for i in 3:
				turn.add_child(_part(_box(s * 1.9, s * 0.05, s * 0.05), dark, Vector3(0, s * (-0.4 + 0.4 * i), -s * 0.4)))
				turn.add_child(_part(_box(s * 1.9, s * 0.05, s * 0.05), dark, Vector3(0, s * (-0.4 + 0.4 * i), s * 0.4)))
			for i in 5:
				turn.add_child(_part(_box(s * 0.05, s * 0.85, s * 0.85), dark, Vector3(s * (-0.9 + 0.45 * i), 0, 0)))
			# the hull on the slip, half its plates missing
			turn.add_child(_part(_box(s * 1.1, s * 0.3, s * 0.36), hullm, Vector3(-s * 0.2, 0, 0)))
			turn.add_child(_part(_box(s * 0.4, s * 0.2, s * 0.26), lit, Vector3(s * 0.55, s * 0.02, 0)))
			turn.add_child(_part(_box(s * 0.3, s * 0.34, s * 0.3), hullm, Vector3(-s * 0.95, s * 0.5, s * 0.5)))
		"citadel":
			turn.add_child(_part(_cyl(s * 0.42, s * 0.55, s * 1.1, 8), hullm))
			turn.add_child(_part(_cyl(s * 0.6, s * 0.6, s * 0.12, 8), lit, Vector3(0, s * 0.3, 0)))
			turn.add_child(_part(_cyl(0.0, s * 0.42, s * 0.5, 8), dark, Vector3(0, s * 0.8, 0)))
			for i in 4:
				var a := i * PI / 2.0
				turn.add_child(_part(_box(s * 0.08, s * 1.3, s * 0.5), dark, Vector3(cos(a) * s * 0.75, -s * 0.1, sin(a) * s * 0.75), Vector3(0, -rad_to_deg(a), 0)))
			turn.add_child(_part(_torus(s * 0.62, s * 0.65), glow, Vector3(0, s * 0.3, 0)))
		"spire":
			turn.add_child(_part(_cyl(0.0, s * 0.22, s * 1.5, 8), hullm, Vector3(0, s * 0.75, 0)))
			turn.add_child(_part(_cyl(s * 0.22, 0.0, s * 0.9, 8), dark, Vector3(0, -s * 0.45, 0)))
			turn.add_child(_part(_torus(s * 0.5, s * 0.58), lit))
			turn.add_child(_part(_torus(s * 0.58, s * 0.6), glow))
			for i in 3:
				turn.add_child(_part(_box(s * 1.1, s * 0.03, s * 0.03), dark, Vector3.ZERO, Vector3(0, i * 60.0, 0)))
		"camp":
			turn.add_child(_part(_cyl(s * 0.26, s * 0.26, s * 0.5, 10), hullm))
			turn.add_child(_part(_cyl(s * 0.28, s * 0.28, s * 0.08, 10), lit, Vector3(0, s * 0.1, 0)))
			for sx in [-1.0, 1.0]:
				turn.add_child(_part(_box(s * 0.5, s * 0.03, s * 0.03), dark, Vector3(sx * s * 0.45, 0, 0)))
				turn.add_child(_part(_box(s * 0.6, s * 0.02, s * 0.4), panel, Vector3(sx * s * 0.95, 0, 0)))
		_:
			turn.add_child(_part(_torus(s * 0.8, s), hullm))
			turn.add_child(_part(_torus(s * 1.0, s * 1.03), glow))
			turn.add_child(_part(_cyl(s * 0.22, s * 0.22, s * 0.9), lit))
			turn.add_child(_part(_cyl(s * 0.1, s * 0.1, s * 1.6), dark))
			for i in 3:
				turn.add_child(_part(_box(s * 1.7, s * 0.07, s * 0.07), dark, Vector3.ZERO, Vector3(0, i * 60.0, 0)))
	# the docking bay: an arm out toward the world with a green frame at its end (it does not spin)
	var arm_to := Vector3(-s * 1.1, -s * 0.25, s * 0.9)
	var arm := _part(_box(s * 0.07, s * 0.07, arm_to.length()), dark, arm_to * 0.5)
	n.add_child(arm)
	arm.look_at_from_position(arm_to * 0.5, arm_to, Vector3.UP)
	var bay_glow := Space.glow_mat(Color(0.3, 1.0, 0.5), 2.2, false)
	for part in [[_box(s * 0.36, s * 0.03, s * 0.03), Vector3(0, s * 0.12, 0)], [_box(s * 0.36, s * 0.03, s * 0.03), Vector3(0, -s * 0.12, 0)],
			[_box(s * 0.03, s * 0.27, s * 0.03), Vector3(s * 0.18, 0, 0)], [_box(s * 0.03, s * 0.27, s * 0.03), Vector3(-s * 0.18, 0, 0)]]:
		n.add_child(_part(part[0], bay_glow, arm_to + part[1]))
	var bay := OmniLight3D.new()
	bay.name = "Bay"
	bay.light_color = Color(0.3, 1.0, 0.5)
	bay.omni_range = s * 1.4
	bay.position = arm_to
	n.add_child(bay)
	# two navigation lamps, red and green
	n.add_child(_part(_box(s * 0.05, s * 0.05, s * 0.05), Space.glow_mat(Color(1.0, 0.2, 0.2), 2.5, false), Vector3(0, s * 0.95, 0)))
	n.add_child(_part(_box(s * 0.05, s * 0.05, s * 0.05), Space.glow_mat(Color(0.3, 1.0, 0.4), 2.5, false), Vector3(0, -s * 0.95, 0)))
	return n

# ---------------------------------------------------------------- docking approach

func set_course(w: String) -> void:
	if _docking != "":
		return
	_work = {}
	super.set_course(w)

## A at a world in reach: the approach begins. A again while it runs: straight in.
func dock_here() -> void:
	if _docking != "":
		_dock_t = DOCK_SECS
		return
	super.dock_here()

func _arrive(w: String) -> void:
	if not _planets.has(w) or not is_visible_in_tree() or overview:
		super._arrive(w)
		return
	target = ""
	near = ""
	_work = {}
	_docking = w
	_dock_t = 0.0
	_dock_from = engine.ship_pos
	docking_started.emit()

func _dock_step(delta: float) -> void:
	_dock_t += delta
	var k := clampf(_dock_t / DOCK_SECS, 0.0, 1.0)
	var goal: Vector2 = engine.pos_of(_docking)
	var at: Vector2 = _dock_from.lerp(goal, smoothstep(0.0, 1.0, k))
	if at.distance_to(engine.ship_pos) > 0.01:
		_heading = (at - engine.ship_pos).angle()
	engine.ship_pos = at          # no engine.fly(): nothing happens to a ship on its final approach
	_throttle = lerpf(_throttle, 0.35 * (1.0 - k), clampf(delta * 4.0, 0.0, 1.0))
	_moving = k < 1.0
	if k >= 1.0:
		var w := _docking
		_docking = ""
		super._arrive(w)

# ---------------------------------------------------------------- asteroid fields and wrecks

func _site_is_open(sd: Dictionary) -> bool:
	return not site_open.is_valid() or bool(site_open.call(sd))

func _build_sites() -> void:
	sites = Sites.make(engine)
	_site_nodes = {}
	near_site = {}
	for sd in sites:
		var root := Node3D.new()
		root.position = Space.to3(sd.pos)
		_space.add_child(root)
		var glow: Node3D
		if str(sd.kind) == "field":
			var reach: float = sd.r
			root.add_child(Space.rocks(46, hash(str(sd.id)) % 9000, func(_i: int, rng: RandomNumberGenerator) -> Transform3D:
				var a := rng.randf() * TAU
				var d := sqrt(rng.randf()) * reach * 0.9
				# above and below the plane the ship flies in: it passes between them, never through one
				var up := rng.randf_range(4.0, 11.0) * (1.0 if rng.randf() < 0.5 else -1.0)
				return Space.rock_xform(rng, Vector3(cos(a) * d, up, sin(a) * d), rng.randf_range(0.7, 2.4))))
			# the ore: a few bright seams among the rocks, gone while the field is mined out
			glow = Node3D.new()
			var orem := Space.glow_mat(Color(0.3, 1.0, 0.85), 2.2, false)
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = hash(str(sd.id))
			for i in 7:
				var sm := SphereMesh.new()
				sm.radius = rng2.randf_range(0.35, 0.8)
				sm.height = sm.radius * 2.0
				sm.radial_segments = 8
				sm.rings = 4
				var a2 := rng2.randf() * TAU
				glow.add_child(_part(sm, orem, Vector3(cos(a2) * rng2.randf_range(4.0, reach * 0.6), rng2.randf_range(2.5, 6.0) * (1.0 if i % 2 == 0 else -1.0), sin(a2) * rng2.randf_range(4.0, reach * 0.6))))
			root.add_child(glow)
		else:
			var hulk := Space.ship(TRAFFIC_MODELS[absi(hash(str(sd.id))) % TRAFFIC_MODELS.size()], 12.0, [0.0, 0.3, 0.65])
			hulk.name = "Hulk"
			hulk.rotation = Vector3(0.6, float(hash(str(sd.id)) % 628) / 100.0, 0.9)
			hulk.position.y = 5.0
			root.add_child(hulk)
			root.add_child(Space.rocks(14, hash(str(sd.id)) % 9000, func(_i: int, rng: RandomNumberGenerator) -> Transform3D:
				var a := rng.randf() * TAU
				return Space.rock_xform(rng, Vector3(cos(a) * rng.randf_range(5.0, 16.0), 5.0 + rng.randf_range(-5.0, 5.0), sin(a) * rng.randf_range(5.0, 16.0)), rng.randf_range(0.25, 0.9))))
			# a distress lamp that still blinks while there is something left to take
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.3, 0.2)
			lamp.omni_range = 16.0
			lamp.position.y = 7.0
			root.add_child(lamp)
			glow = lamp
		_site_nodes[str(sd.id)] = {"node": root, "glow": glow}

## The point a site's beam aims at (an ore seam / the hulk).
func _site_aim(sd: Dictionary) -> Vector3:
	var nodes: Dictionary = _site_nodes.get(str(sd.id), {})
	if nodes.is_empty():
		return Space.to3(sd.pos)
	if str(sd.kind) == "field" and (nodes.glow as Node3D).get_child_count() > 0:
		var best: Node3D = (nodes.glow as Node3D).get_child(0)
		for ch in (nodes.glow as Node3D).get_children():
			if (ch as Node3D).global_position.distance_to(_ship_root.position) < best.global_position.distance_to(_ship_root.position):
				best = ch
		return best.global_position
	return (nodes.node as Node3D).position + Vector3(0, 5.0, 0)

func _update_near() -> void:
	super._update_near()
	var found := {}
	if engine.loc == "" and near == "" and not at_gate:
		for sd in sites:
			if engine.ship_pos.distance_to(sd.pos) < float(sd.r):
				found = sd
	if str(found.get("id", "")) != str(near_site.get("id", "")):
		near_site = found
		site_changed.emit(near_site)

func site_ready() -> bool:
	return not near_site.is_empty() and _work.is_empty() and _docking == "" and target == "" and _site_is_open(near_site)

## Cut ore / strip the wreck in reach. The ship holds still; the stick breaks it off.
func start_work() -> void:
	if not site_ready():
		return
	_work = {"site": near_site, "t": 0.0, "dur": 3.5 if str(near_site.kind) == "field" else 5.0}
	work_started.emit()

func _work_step(delta: float) -> void:
	_throttle = lerpf(_throttle, 0.0, clampf(delta * 5.0, 0.0, 1.0))
	_moving = false
	if _stick().length() > 0.5:
		_work = {}
		return
	_work.t = float(_work.t) + delta
	var aim := _site_aim(_work.site)
	var flat: Vector2 = Vector2(aim.x, aim.z) - engine.ship_pos
	if flat.length() > 0.5:
		_heading = lerp_angle(_heading, flat.angle(), clampf(delta * 3.0, 0.0, 1.0))
	if float(_work.t) >= float(_work.dur):
		var sd: Dictionary = _work.site
		_work = {}
		Space.explode(_space, aim, 1.4, Color(0.4, 1.0, 0.85) if str(sd.kind) == "field" else Color(1.0, 0.7, 0.3))
		site_done.emit(sd)

# ---------------------------------------------------------------- other ships on the lanes

func _build_traffic() -> void:
	_traffic = []
	var worlds: Array = engine.worlds_in(engine.sector)
	if worlds.size() < 2:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(engine.sector + "traffic")
	# two convoys of three (a freighter and two that keep station on it) and two ships alone
	for g in 4:
		var from: String = worlds[rng.randi() % worlds.size()]
		var to: String = worlds[rng.randi() % worlds.size()]
		if to == from:
			to = worlds[(worlds.find(from) + 1) % worlds.size()]
		var k := rng.randf()
		var speed := rng.randf_range(9.0, 15.0)
		var look := [rng.randf(), 0.9, 1.0]
		var owner_f: String = engine.faction_of(from)
		if owner_f == "none":
			for w2 in worlds:
				if engine.faction_of(w2) != "none":
					owner_f = engine.faction_of(w2)
					break
		for j in (3 if g < 2 else 1):
			var node := Space.ship(TRAFFIC_MODELS[(g + j) % TRAFFIC_MODELS.size()], 3.6 if j == 0 else 2.6, look)
			_space.add_child(node)
			_traffic.append({"node": node, "from": from, "to": to, "k": k, "speed": speed, "pos": engine.pos_of(from),
				"off": Vector2.ZERO if j == 0 else Vector2(-7.0, 6.0 if j == 1 else -6.0), "lead": j == 0, "lane": 9.0 + 2.5 * g,
				"faction": owner_f if g < 2 else "", "cid": "%s_c%d" % [engine.sector, g]})

func _tick_scenery(delta: float) -> void:
	_tick_blockade(delta)
	var worlds: Array = engine.worlds_in(engine.sector)
	for t in _traffic:
		var a: Vector2 = engine.pos_of(t.from)
		var b: Vector2 = engine.pos_of(t.to)
		var dist := maxf(a.distance_to(b), 1.0)
		t.k = float(t.k) + float(t.speed) * delta / dist
		if float(t.k) >= 1.0 and t.lead:
			# the leader picks the next port; its two followers take the same leg
			var nxt: String = worlds[(worlds.find(t.to) + 1 + int(_clock) % maxi(1, worlds.size() - 1)) % worlds.size()]
			if nxt == t.to:
				nxt = worlds[(worlds.find(t.to) + 1) % worlds.size()]
			for u in _traffic:
				if u.from == t.from and u.to == t.to and not u.lead and is_equal_approx(float(u.speed), float(t.speed)):
					u.from = t.to
					u.to = nxt
					u.k = 0.0
			t.from = t.to
			t.to = nxt
			t.k = 0.0
			continue
		var dir := (b - a) / dist
		var p: Vector2 = a.lerp(b, clampf(float(t.k), 0.0, 1.0)) + dir * float(t.off.x) + dir.orthogonal() * float(t.off.y)
		t.pos = p
		var node: Node3D = t.node
		node.position = Space.to3(p, 1.0, _dome(p) + float(t.lane))
		node.rotation.y = Space.yaw_of(dir.angle())
	for sd in sites:
		var nodes: Dictionary = _site_nodes.get(str(sd.id), {})
		if nodes.is_empty():
			continue
		var open := _site_is_open(sd)
		if str(sd.kind) == "field":
			(nodes.glow as Node3D).visible = open
			(nodes.node as Node3D).rotate_y(delta * 0.01)
		else:
			(nodes.node.get_node("Hulk") as Node3D).rotate_object_local(Vector3(0.3, 1.0, 0.2).normalized(), delta * 0.12)
			(nodes.glow as OmniLight3D).light_energy = (2.5 if fmod(_clock, 1.6) < 0.25 else 0.0) if open else 0.0
	if _work_beam != null:
		if _work.is_empty():
			_work_beam.visible = false
		else:
			var fwd := Vector3(cos(_vis_h), 0.0, sin(_vis_h))
			Space.place_beam(_work_beam, _ship_root.position + fwd * _ship_len * 0.5, _site_aim(_work.site), 0.12 + 0.05 * sin(_clock * 40.0), 0.85)

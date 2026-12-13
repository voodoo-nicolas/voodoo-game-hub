extends "res://scripts/games/the_runner/the_runner_map.gd"

## The sector in 3D (owner 2026-12-13: "recreate it so you're flying on a space ship", two views:
## from inside the ship or from outside). It is the sector map's own flight (the_runner_map.gd: the
## same course, autopilot, docking, gate, fuel and mid-flight events, all through engine.fly()),
## shown as real space: the sector's star or black hole, its worlds as planets with a ring station
## above each, the gate, drifting rocks, and your ship from its hull tier.
## Map pixels are metres here (x stays x, the map's y is z); the ship climbs over a planet's dome
## instead of flying through it, so a docked ship sits on top of its world next to the station.
## Flying by hand: the stick turns the ship and pushes it forward (pull back = brake). 🔭 still
## opens the flat sector chart (the parent's drawing) to pick a far world.
## Views: outside (a chase camera) or cockpit (the camera in the nose, the canopy and dashboard
## drawn over the picture); `cockpit` is set by the game (🎥, the Pad's Y, key V).

const Space = preload("res://scripts/games/the_runner/the_runner_space.gd")

const TURN := 1.9              # radians per second at full stick
const RADAR_RANGE := 520.0     # map px from the scope's centre to its rim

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
var _speed := 0.0              # map px per second, for the dust and the gauge
var _ship_len := 3.4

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
		var st := Space.station(4.2, _world_color(w))
		st.position = Space.to3(wp, 1.0, r + 3.5) + Vector3(9.0, 0, -13.0)
		st.rotation_degrees.x = 18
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
	return "%s:%s:%s:%s:%d" % [Space.player_key(engine), engine.flags.get("paint", ""), engine.flags.get("paint_on", true),
		engine.ghost_core(), engine.sockets("engines")]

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
	if not hold and is_visible_in_tree() and engine.encounter.is_empty():
		_fly_step(delta)
	else:
		_throttle = lerpf(_throttle, 0.0, clampf(delta * 4.0, 0.0, 1.0))
		_moving = false
	_speed = lerpf(_speed, engine.ship_pos.distance_to(before) / maxf(delta, 0.001), clampf(delta * 6.0, 0.0, 1.0))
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
	for w in _planets:
		(_planets[w].node as Node3D).rotate_y(delta * 0.03)
		(_planets[w].station as Node3D).rotate_object_local(Vector3.UP, delta * 0.4)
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

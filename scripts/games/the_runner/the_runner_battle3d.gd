extends "res://scripts/games/the_runner/the_runner_battle_view.gd"

## The battle as a 3D dogfight (owner 2026-12-13: a 3D space shooter, seen from inside or outside
## the ship). The rules are the same sim (the_runner_battle.gd, flat arena, same numbers); this
## screen flies it as a shooter and shows it in space:
## - the ship always moves: the stick turns the nose (left / right) and sets the speed (up = full
##   burn, which also dodges better; down = slow);
## - FIRE (the Pad's A, Space) shoots while the target is inside the guns' cone (sim.manual);
##   the Auto-fire option, or an app without the Pad, lets the guns fire by themselves;
## - X or a tap on an enemy changes target, B = shields, Y / 🎥 / V = cockpit or outside view;
## - the ability column (Evade, Hack, Board, calls, Flee) is the flat screen's own.
## Arena units become metres with K; enemies ride a little above and below the plane.

const Space = preload("res://scripts/games/the_runner/the_runner_space.gd")

const K := 0.045               # metres per arena unit
const TURN := 2.6              # radians per second at full stick

var cockpit := false
var auto_fire := false
var _vp: SubViewport
var _space: Node3D
var _cam: Camera3D
var _me_root: Node3D
var _me_body: Node3D
var _me_shield: MeshInstance3D
var _flames: Array = []
var _foes3: Array = []         # per foe: {root, body, shield, alive, alt, len}
var _allies3: Array = []
var _beams_mine: Array = []
var _beams_foe: Array = []
var _dust: MultiMeshInstance3D
var _spore: MeshInstance3D
var _head := 0.0
var _turn := 0.0
var _bank := 0.0
var _cam_h := 0.0
var _shake := 0.0
var _hit_flash := 0.0
var _len := 3.4
var _font: Font

func _build_scene() -> void:
	_font = get_theme_default_font()
	_vp = Space.viewport(self)
	_space = Node3D.new()
	_vp.add_child(_space)
	_space.add_child(Space.environment(engine.sector))
	var mood: Dictionary = Space.MOODS.get(engine.sector, Space.MOODS.cradle_reach)
	var mid := Space.to3(Battle.ARENA / 2.0, K)
	var has_sun := false
	for h in D.SECTORS[engine.sector].hazards:
		if str(h.kind) == "sun":
			has_sun = true
	if has_sun:
		var star := Space.sun(60.0, mood.light)
		star.position = mid + Vector3(700, 180, -1100)
		_space.add_child(star)
	else:
		var hole := Space.black_hole(70.0, Color(0.45, 0.95, 0.90))
		hole.position = mid + Vector3(500, 120, -900)
		_space.add_child(hole)
		var dl := DirectionalLight3D.new()
		dl.light_color = mood.light
		dl.light_energy = 1.2
		dl.rotation_degrees = Vector3(-35, 40, 0)
		_space.add_child(dl)
	if engine.loc != "":
		# a fight over a world: it fills the sky below
		var ball := Space.planet(str(D.WORLDS[engine.loc].view), 150.0, float(hash(engine.loc) % 1000) / 37.0)
		ball.position = mid + Vector3(60, -190, -150)
		_space.add_child(ball)
	var span := Space.to3(Battle.ARENA, K)
	_space.add_child(Space.rocks(46, 5 + hash(str(engine.encounter.get("enemy", ""))) % 40, func(_i: int, rng: RandomNumberGenerator) -> Transform3D:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var at := Vector3(rng.randf_range(-60.0, span.x + 60.0), side * rng.randf_range(9.0, 36.0), rng.randf_range(-60.0, span.z + 60.0))
		return Space.rock_xform(rng, at, rng.randf_range(0.5, 2.6))))
	# the edge of the fight: four faint lines of light
	var edge_mat := Space.glow_mat(Color(UI.c("accent"), 0.16), 1.0)
	for e in [[Vector3(span.x / 2.0, 0, 0), Vector3(span.x, 0.08, 0.08)], [Vector3(span.x / 2.0, 0, span.z), Vector3(span.x, 0.08, 0.08)],
			[Vector3(0, 0, span.z / 2.0), Vector3(0.08, 0.08, span.z)], [Vector3(span.x, 0, span.z / 2.0), Vector3(0.08, 0.08, span.z)]]:
		var line := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = e[1]
		line.mesh = bx
		line.position = e[0]
		line.material_override = edge_mat
		_space.add_child(line)
	_dust = Space.dust(60)
	_space.add_child(_dust)
	# you
	_len = float(Space.PLAYER_LENGTH[Space.player_key(engine)])
	_me_root = Node3D.new()
	_space.add_child(_me_root)
	_me_body = Node3D.new()
	_me_root.add_child(_me_body)
	_me_body.add_child(Space.player_ship(engine))
	var n: int = clampi(engine.sockets("engines"), 1, 3)
	for i in n:
		var f := Space.flame(_len * 0.05)
		f.position = Vector3((i - (n - 1) / 2.0) * _len * 0.16, 0.0, _len * 0.46)
		_me_body.add_child(f)
		_flames.append(f)
	_me_shield = Space.shield(_len * 0.72)
	_me_root.add_child(_me_shield)
	# them
	var count: int = sim.foes.size()
	for i in count:
		var fo: Dictionary = sim.foes[i]
		var flen := clampf(3.2 + float(fo.max) / 110.0, 3.4, 7.0)
		var root := Node3D.new()
		_space.add_child(root)
		var body := Node3D.new()
		root.add_child(body)
		body.add_child(Space.enemy_ship(str(fo.get("sprite", "space/enemy_black_1")), flen))
		var ef := Space.flame(flen * 0.06, Color(1.0, 0.45, 0.25, 0.9))
		ef.position.z = flen * 0.46
		ef.scale.z = flen * 0.3
		body.add_child(ef)
		var sh: MeshInstance3D = null
		if float(fo.max_shield) > 0.0:
			sh = Space.shield(flen * 0.72, Color(1.0, 0.45, 0.35))
			root.add_child(sh)
		root.rotation.y = Space.yaw_of(PI)
		_foes3.append({"root": root, "body": body, "shield": sh, "alive": true, "alt": (i - (count - 1) / 2.0) * 0.9, "len": flen})
	for i in 8:
		var bm := Space.beam(Color(0.35, 1.0, 0.55))
		_space.add_child(bm)
		_beams_mine.append(bm)
		var bf := Space.beam(Color(1.0, 0.32, 0.26))
		_space.add_child(bf)
		_beams_foe.append(bf)
	_spore = MeshInstance3D.new()
	_spore.mesh = Space._sphere(220.0 * K, 20)
	_spore.material_override = Space.glow_mat(Color(0.7, 0.5, 1.0, 0.10), 1.0)
	_spore.position = Space.to3(Battle.ARENA * Vector2(0.75, 0.5), K)
	_spore.visible = false
	_space.add_child(_spore)
	_cam = Camera3D.new()
	_cam.near = 0.1
	_cam.far = 4000.0
	_space.add_child(_cam)
	_cam.current = true
	_field = Control.new()
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.draw.connect(_draw_field)
	add_child(_field)
	_sync3d(0.0)

func set_cockpit(on: bool) -> void:
	cockpit = on

# ---------------------------------------------------------------- flying and shooting

func _manual() -> bool:
	return not auto_fire and pad != null and is_instance_valid(pad)

func _fire_held() -> bool:
	if pad != null and is_instance_valid(pad) and pad.visible and pad.is_down("a"):
		return true
	if InputMap.has_action("pad_a") and Input.is_action_pressed("pad_a"):
		return true
	return Input.is_key_pressed(KEY_SPACE)

func _read_move(delta: float) -> Vector2:
	var s := _stick()
	_turn = s.x
	_head = wrapf(_head + s.x * TURN * delta, -PI, PI)
	var thr := clampf(0.55 - 0.45 * s.y, 0.1, 1.0)
	sim.manual = _manual()
	sim.aim = _head
	sim.trigger = _fire_held()
	return Vector2.from_angle(_head) * thr

func _process(delta: float) -> void:
	if sim == null or get_tree().paused:
		return
	super._process(delta)
	_sync3d(delta)

func _sounds() -> void:
	for i in range(_shots_seen, sim.shots.size()):
		if not sim.shots[i].mine and sim.shots[i].hit:
			_shake = 0.3
			_hit_flash = 1.0
	super._sounds()

func _gui_input(event: InputEvent) -> void:
	if sim == null or _ended:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var i := _foe_on_screen(event.position)
			if i >= 0:
				sim.pick_target(i)
			else:
				_dragging = true
				_drag_from = event.position
				_drag = Vector2.ZERO
		else:
			_dragging = false
			_drag = Vector2.ZERO
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_drag = event.position - _drag_from
		accept_event()

func _foe_on_screen(at: Vector2) -> int:
	var best := -1
	var bd := 80.0
	for i in sim.foes.size():
		if not sim.foes[i].alive:
			continue
		var pr := Space.project(_cam, (_foes3[i].root as Node3D).position)
		if pr.ok and at.distance_to(pr.at) < bd:
			bd = at.distance_to(pr.at)
			best = i
	return best

# ---------------------------------------------------------------- the 3D picture

func _alt_of(i: int) -> float:
	return float(_foes3[i].alt) + sin(_clock * 0.7 + i * 2.1) * 0.9

## Height of whoever is nearest an arena point (a shot's far end).
func _alt_near(p: Vector2) -> float:
	var best := 0.0
	var bd := 90.0
	for i in sim.foes.size():
		var d: float = sim.foes[i].pos.distance_to(p)
		if d < bd:
			bd = d
			best = _alt_of(i)
	return best

func _sync3d(delta: float) -> void:
	var k := clampf(delta * 5.0, 0.0, 1.0)
	_shake = maxf(0.0, _shake - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta * 2.5)
	_bank = lerpf(_bank, -_turn, k)
	var me := Space.to3(sim.p.pos, K)
	var speed: float = sim.p.vel.length()
	_me_root.position = me
	_me_root.rotation.y = Space.yaw_of(_head)
	var roll := _bank * 0.7
	if sim.evade_t > 0.0:
		roll += TAU * 2.0 * (1.0 - sim.evade_t / Battle.EVADE_SECS)
	_me_body.rotation.z = roll
	_me_body.visible = not cockpit
	for f in _flames:
		(f as Node3D).scale.z = 0.1 + speed / maxf(1.0, float(sim.p.speed)) * _len * 0.45 * (0.85 + 0.15 * sin(_clock * 33.0))
	var sh: float = float(sim.p.shield) / maxf(1.0, float(sim.p.max_shield)) if int(sim.p.max_shield) > 0 else 0.0
	_me_shield.visible = sh > 0.02 and not cockpit
	(_me_shield.material_override as ShaderMaterial).set_shader_parameter("power", sh * (0.8 + 0.2 * sin(_clock * 5.0)))
	# enemies
	for i in sim.foes.size():
		var f: Dictionary = sim.foes[i]
		var o: Dictionary = _foes3[i]
		var root: Node3D = o.root
		if not f.alive:
			if o.alive:
				o.alive = false
				if f.fled:
					Space.explode(_space, root.position, 0.8, Color(0.6, 0.8, 1.0))   # a jump flash
				else:
					Space.explode(_space, root.position, float(o.len) * 1.5)
				root.visible = false
			continue
		root.position = Space.to3(f.pos, K, _alt_of(i))
		var want := Space.yaw_of((sim.p.pos - f.pos).angle())
		var turned := lerp_angle(root.rotation.y, want, clampf(delta * 4.0, 0.0, 1.0))
		(o.body as Node3D).rotation.z = lerpf((o.body as Node3D).rotation.z, clampf(angle_difference(turned, want) * 3.0, -0.8, 0.8) + float(f.orbit) * 0.25, k)
		root.rotation.y = turned
		root.visible = f.hacked <= 0.0 or fmod(_clock, 0.22) < 0.13
		if o.shield != null:
			var fs: float = float(f.shield) / maxf(1.0, float(f.max_shield))
			(o.shield as MeshInstance3D).visible = fs > 0.02
			((o.shield as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("power", fs * 0.4)
	# called ships
	while _allies3.size() < sim.allies.size():
		var a := Space.ship("Spaceship", 2.6, [0.45, 1.0, 1.0])
		var af := Space.flame(0.16)
		af.position.z = 1.2
		a.add_child(af)
		_space.add_child(a)
		_allies3.append(a)
	for i in _allies3.size():
		var an: Node3D = _allies3[i]
		an.visible = i < sim.allies.size()
		if an.visible:
			var ap := Space.to3(sim.allies[i].pos, K, 1.2 + i * 0.5)
			if ap.distance_to(an.position) > 0.02:
				an.rotation.y = lerp_angle(an.rotation.y, Space.yaw_of(Vector2(ap.x - an.position.x, ap.z - an.position.z).angle()), k)
			an.position = ap
	# shots
	var im := 0
	var ifo := 0
	for s in sim.shots:
		var a3: Vector3
		var b3: Vector3
		var pool: Array = _beams_mine if s.mine else _beams_foe
		var idx := im if s.mine else ifo
		if idx >= pool.size():
			continue
		if s.mine:
			a3 = Space.to3(s.a, K, 1.2 if (s.a as Vector2).distance_to(sim.p.pos) > 30.0 else 0.0)
			b3 = Space.to3(s.b, K, _alt_near(s.b))
			im += 1
		else:
			a3 = Space.to3(s.a, K, _alt_near(s.a))
			b3 = Space.to3(s.b, K)
			ifo += 1
		if not s.hit:
			b3 = a3 + (b3 - a3) * 1.5 + Vector3(0.9, 1.3, -0.7)
		Space.place_beam(pool[idx], a3, b3, 0.09 if s.mine else 0.07, clampf(float(s.t) * 6.0, 0.0, 1.0))
	for j in range(im, _beams_mine.size()):
		(_beams_mine[j] as Node3D).visible = false
	for j in range(ifo, _beams_foe.size()):
		(_beams_foe[j] as Node3D).visible = false
	_spore.visible = sim.spore_t > 0.0
	# the camera
	var fwd := Vector3(cos(_head), 0.0, sin(_head))
	var jolt := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _shake * 0.6
	if cockpit:
		_cam.fov = 80.0
		_cam_h = _head
		_cam.position = me + Vector3.UP * _len * 0.10 + fwd * _len * 0.25 + jolt * 0.3
		_cam.rotation = Vector3(jolt.x * 0.05, Space.yaw_of(_head), _bank * 0.35 + jolt.z * 0.05)
	else:
		_cam.fov = 68.0
		_cam_h = lerp_angle(_cam_h, _head, clampf(delta * 3.2, 0.0, 1.0))
		var back := Vector3(cos(_cam_h), 0.0, sin(_cam_h))
		_cam.position = me - back * _len * 3.4 + Vector3.UP * _len * 1.25 + jolt
		_cam.look_at(me + fwd * _len * 2.4 + Vector3.UP * _len * 0.3)
	Space.update_dust(_dust, _cam.position, fwd * speed * K, 50.0)

# ---------------------------------------------------------------- over the picture

func _blip(p: Vector2) -> Vector2:
	return ((p - sim.p.pos).rotated(-_cam_h - PI / 2.0)) / (Battle.RANGE * 1.5)

func _draw_field() -> void:
	if _cam == null or sim == null:
		return
	var sz := _field.size
	var t: Dictionary = sim.target_foe()
	var in_range: bool = not t.is_empty() and sim.p.pos.distance_to(t.pos) <= Battle.RANGE
	var locked: bool = in_range and (sim.aimed(t) or not sim.manual)
	var blips := []
	for i in sim.foes.size():
		var f: Dictionary = sim.foes[i]
		if not f.alive:
			continue
		blips.append([_blip(f.pos), UI.c("warn") if i == sim.target else UI.c("bad"), 8.0 if i == sim.target else 6.0])
		var pr := Space.project(_cam, (_foes3[i].root as Node3D).position)
		var on: bool = pr.ok and Rect2(Vector2.ZERO, sz).grow(-20.0).has_point(pr.at)
		if on:
			var bar := Rect2(pr.at + Vector2(-26, -44), Vector2(52, 6))
			_field.draw_rect(bar, Color(0, 0, 0, 0.6))
			_field.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(f.hull / f.max, 0.0, 1.0), 6)), UI.c("bad"))
		if i == sim.target:
			var col := UI.c("go") if locked else UI.c("warn")
			if on:
				Space.brackets(_field, pr.at, 34.0, col, 2.5)
				if not in_range:
					_label(pr.at + Vector2(0, 54), UI.tr_s("Out of range"), UI.c("warn"), 15)
			else:
				var dir: Vector2 = (pr.at - sz / 2.0) if pr.ok else Vector2(signf(_blip(f.pos).x + 0.0001), 0.3)
				Space.edge_arrow(_field, sz, dir, col, game.hud_height())
	for al in sim.allies:
		blips.append([_blip(al.pos), UI.c("go"), 5.0])
	# where the guns point
	var fwd := Vector3(cos(_head), 0.0, sin(_head))
	var ahead := Space.project(_cam, Space.to3(sim.p.pos, K) + fwd * Battle.RANGE * K * 0.6)
	if ahead.ok:
		var rc := UI.c("go") if locked else Color(UI.c("accent"), 0.8)
		_field.draw_arc(ahead.at, 15.0, 0, TAU, 24, rc, 2.0, true)
		_field.draw_multiline(PackedVector2Array([ahead.at + Vector2(-24, 0), ahead.at + Vector2(-9, 0), ahead.at + Vector2(9, 0),
			ahead.at + Vector2(24, 0), ahead.at + Vector2(0, -24), ahead.at + Vector2(0, -9), ahead.at + Vector2(0, 9), ahead.at + Vector2(0, 24)]), rc, 2.0)
	var rr := sz.y * 0.085
	if cockpit:
		var dy := Space.cockpit(_field, sz, UI.c("accent"), _clock)
		Space.radar(_field, Vector2(sz.x / 2.0, dy - sz.y * 0.10 + rr + 8.0), rr, blips, UI.c("accent"))
		var gw := sz.x * 0.10
		Space.gauge(_field, _font, Vector2(sz.x * 0.385 - gw, dy + sz.y * 0.035), gw, UI.tr_s("Throttle"), sim.p.vel.length() / maxf(1.0, float(sim.p.speed)), UI.c("accent"))
		Space.gauge(_field, _font, Vector2(sz.x * 0.615, dy + sz.y * 0.035), gw, UI.tr_s("Hull"), float(sim.p.hull) / maxf(1.0, float(sim.p.max_hull)), UI.c("go"))
		if int(sim.p.max_shield) > 0:
			Space.gauge(_field, _font, Vector2(sz.x * 0.615, dy + sz.y * 0.085), gw, UI.tr_s("Shield"), float(sim.p.shield) / float(sim.p.max_shield), UI.c("clean"))
	else:
		Space.radar(_field, Vector2(rr + 18.0, game.hud_height() + rr + 24.0), rr, blips, UI.c("accent"))
	if _hit_flash > 0.0:
		_field.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.15, 0.1, 0.22 * _hit_flash))

func _label(at: Vector2, text: String, col: Color, fs: int) -> void:
	var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var lp := at - Vector2(tw / 2.0, 0)
	_field.draw_string_outline(_font, lp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
	_field.draw_string(_font, lp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

extends Node3D

## Turned (3D): the camera. In free play it floats round her and goes only where the player turns it (owner 2026-12-27: "a free
## floating camera, that i can turn when i want"): mouse, drag or right stick turn it, wheel / pinch / right stick pressed bring it
## nearer or further, walls push it in. In the prologue, the dialogues (it cuts to whoever speaks) and at the mirror it has places
## of its own, and there too the player can look round.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const L_HER := 1 << 1            # she alone is drawn on this layer, so that a camera inside her head can leave her out (the mirror sees her)

var world                        # turned2_world.gd
var cam: Camera3D
var yaw := 0.0                   # the way it looks (0 = +z, like the people)
var pitch := -0.06
var pulse := 0.0                 # the heartbeat (0..0.03)
var shake := 0.0
var invert_y := false
var speed := 1.0                 # the player's own look speed
var eyes := false                # the player's choice: see through her eyes
var _dist := 2.0
var _pivot := Vector3.INF
var _mode := "follow"            # follow, shot, mirror
var _peek := Vector2.ZERO        # how far the player has turned a shot away from its picture (left / right, up / down)
var _before: Array = []          # yaw, pitch and where she stood when the shots began: it goes back to that view
static var zoom := 1.0           # the player's own distance (kept while the app runs)
var _shot := {}                  # {"from", "to", "fov", "t"}
var _shot_n := 0
var _hidden := false
var _side := 1.0

func _ready() -> void:
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 260.0
	cam.fov = 60.0
	add_child(cam)
	cam.make_current()

func ahead() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))

## A push (x right, y back) as a direction in the world.
func to_world(d: Vector2) -> Vector3:
	if d.length() < 0.01:
		return Vector3.ZERO
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var r := f.cross(Vector3.UP)
	return (r * d.x - f * d.y).normalized()

## Turned by the player: a movement in screen units, and what made it ("mouse", "touch").
func look_by(rel: Vector2, how: String) -> void:
	var k := T.f("camera." + how) * speed
	if world.mode in ["gaze", "feed", "plate"]:  # the view has a will of its own just then (turned2_gaze.gd, turned2_feed.gd, turned2_plate.gd)
		(world.act2.gaze if world.mode == "gaze" else (world.act2.feed if world.mode == "feed" else world.act2.city.errands.plate)).turn(Vector2(-rel.x * k, -rel.y * k * (-1.0 if invert_y else 1.0)))
		return
	_turn(-rel.x * k, -rel.y * k * (-1.0 if invert_y else 1.0))

## Nearer (-1), further (1), or the next of three distances (0).
func zoom_by(steps: float) -> void:
	if steps == 0.0:
		zoom = 1.6 if zoom < 1.3 and zoom >= 0.95 else (0.6 if zoom >= 1.3 else 1.0)
	else:
		zoom = clampf(zoom * pow(1.12, steps), T.f("camera.zoom_min"), T.f("camera.zoom_max"))

## Is the camera turned round her (true), or does it look about from where a shot has put it?
func _floats() -> bool:
	return _mode == "follow" and (world.mode != "prologue" or world._pose != "lying")

var turned := 0.0                 # how far the player has turned it altogether (the world tells how, until they have)
func _turn(dy: float, dp: float) -> void:
	turned += absf(dy)
	if not _floats():
		var most := deg_to_rad(80.0 if world.mode == "prologue" else clampf(cam.fov * 1.3, 14.0, 65.0))
		_peek = Vector2(clampf(_peek.x + dy, -most, most), clampf(_peek.y + dp, -most * 0.6, most * 0.6))
		return
	yaw = wrapf(yaw + dy, -PI, PI)
	pitch = clampf(pitch + dp, deg_to_rad(T.f("camera.pitch_min_deg")), deg_to_rad(T.f("camera.pitch_max_deg")))

func snap(p_yaw: float) -> void:
	yaw = p_yaw
	pitch = -0.08
	_pivot = Vector3.INF
	_dist = 1.2
	_mode = "follow"
	_peek = Vector2.ZERO
	_before = []
	if world.player != null and world.area != null:
		_follow(0.016)

## The place she walks in has other metres than the one before (turned2_tunnels.gd LINKS): the camera moves over with her.
func shift(by: Vector3) -> void:
	if _pivot != Vector3.INF:
		_pivot += by
	if _before.size() == 3:
		_before[2] += by
	cam.global_position += by

func free_look() -> void:
	if _mode != "follow":
		_mode = "follow"
		_peek = Vector2.ZERO
		if _before.size() == 3 and (_before[2] as Vector3).distance_to(world.player.position) < 0.9:
			yaw = _before[0]                         # the view the player had chosen
			pitch = _before[1]
		else:
			yaw = world.player.yaw
			pitch = -0.08
		_pivot = Vector3.INF
		_dist = 1.4

func tick(dt: float) -> void:
	if not world.mode in ["gaze", "feed", "plate"]:
		var j: Vector2 = world.hud.look_stick()
		if j.length() > 0.12:
			_turn(-j.x * T.f("camera.joy") * dt * speed, -j.y * T.f("camera.joy") * 0.7 * dt * speed * (-1.0 if invert_y else 1.0))
	if world.mode == "prologue":
		_bed(dt)
	elif _mode == "follow":
		_follow(dt)
	else:
		_play_shot(dt)
	if _peek != Vector2.ZERO and not _floats():
		cam.basis = Basis(Vector3.UP, _peek.x) * cam.basis * Basis(Vector3.RIGHT, _peek.y)
	_make_way()
	# while she chooses, the picture hangs lower, so the answers do not lie over the face
	_low = lerpf(_low, 1.0 if _mode == "shot" and world.hud.choosing() and not _shot.has("fixed") else 0.0, 1.0 - exp(-4.0 * dt))
	cam.v_offset = 0.0 if _low < 0.01 or _mode != "shot" or _shot.is_empty() else -_low * 0.30 * (_shot.from as Vector3).distance_to(_shot.to) * tan(deg_to_rad(cam.fov * 0.5))
	if pulse > 0.0:
		cam.fov -= pulse * 40.0
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 1.6)
		cam.position += Vector3(sin(world._t * 47.0), sin(world._t * 39.0 + 2.0), 0) * shake * 0.03

func _show_her(on: bool) -> void:
	if on != _hidden:
		return
	_hidden = not on
	cam.cull_mask = 0xFFFFF if on else 0xFFFFF & ~L_HER

func _follow(dt: float) -> void:
	var p = world.player
	var indoor: bool = world.area.indoor or world.area.close
	var h := T.f("camera.height") * (0.74 if world.engine.sneaking else 1.0)
	var want: Vector3 = p.position + Vector3(0, h, 0)
	if _pivot == Vector3.INF or _pivot.distance_to(want) > 3.0:
		_pivot = want
	_pivot = _pivot.lerp(want, 1.0 - exp(-T.f("camera.follow") * dt))
	var d := ahead()
	var r := d.cross(Vector3.UP).normalized()
	var fov := T.f("camera.fov_indoor" if indoor else "camera.fov")
	if eyes:
		_show_her(false)
		var bob := sin(world._t * 7.4) * 0.018 * clampf(p.speed / 2.0, 0.0, 1.0)
		cam.look_at_from_position(_pivot + Vector3(0, bob, 0) + p.ahead() * 0.10, _pivot + Vector3(0, bob, 0) + d * 5.0)
		cam.fov = fov + 6.0
		return
	var full := T.f("camera.dist_indoor" if indoor else "camera.dist") * zoom
	# near her it looks past her shoulder; from further off she stands in the middle
	var beside := T.f("camera.shoulder") * clampf(1.6 - zoom * 0.7, 0.0, 1.0)
	var side: Vector3 = _pivot + r * _reach(_pivot, r, beside) if beside > 0.01 else _pivot
	var room := _reach(side, -d + Vector3(0, 0.06, 0), full)
	_dist = minf(room, lerpf(_dist, room, 1.0 - exp(-4.0 * dt)))
	var at := side - d * _dist + Vector3(0, 0.06 * _dist, 0)
	_show_her(_dist > 0.62)
	if _dist <= 0.62:
		at = _pivot + r * 0.05 + p.ahead() * 0.05
	at.y = maxf(at.y, world.area.ground(Vector3(at.x, p.position.y, at.z)) + 0.16)           # (looking up at her or at the roofs: not from under the street)
	cam.look_at_from_position(at, at + d)
	var run := clampf((p.speed - 2.2) / 2.0, 0.0, 1.0)
	cam.fov = lerpf(cam.fov, fov + run * 5.0, 1.0 - exp(-5.0 * dt))

## Somebody who stands where the camera is does not fill the picture: only their shadow stays. In a shot everybody is there.
func _make_way() -> void:
	for n in world._npcs + [world._follower]:
		if n == null or n.who == null or n.who.body == null:
			continue
		var d: float = Vector2(n.position.x - cam.position.x, n.position.z - cam.position.z).length()
		n.who.ghost(_mode == "follow" and d < (1.20 if n.who.ghosted else 1.05))

## How far a small ball gets from a towards dir (walls and awnings stop it).
func _reach(a: Vector3, dir: Vector3, ln: float) -> float:
	var s := SphereShape3D.new()
	s.radius = 0.13
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, a)
	q.motion = dir.normalized() * ln
	q.collision_mask = 2 | 16              # (Build.L_NO_VIEW: she stops at railings, the camera looks through them)
	var hit := get_world_3d().direct_space_state.cast_motion(q)
	return ln * hit[0] if hit.size() == 2 else ln

func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 3)
	q.hit_back_faces = true
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ---------------------------------------------------------------- shots

var _sat := false
var _subject = null            # the Person in the picture; when they get up or sit down, the camera goes with them
var _args: Array = []
var _sub_at := Vector3.ZERO
var _low := 0.0
var _sub_last := Vector3.ZERO
var _sub_still := 0.0

func _cut(from: Vector3, to: Vector3, fov: float, push: float = 0.10) -> void:
	_subject = null
	if _mode == "follow":
		_before = [yaw, pitch, world.player.position]
	_peek = Vector2.ZERO
	_shot = {"from": from, "to": to, "fov": fov, "t": 0.0, "push": push}
	_mode = "shot"
	_play_shot(0.0)

func _play_shot(dt: float) -> void:
	if _shot.is_empty():
		return
	_shot.t += dt
	if _shot.has("then") and _shot.t > _shot.until:
		_shot = (_shot.then as Callable).call()
	if _shot.has("aim"):
		(_shot.aim as Callable).call()
	var k: float = 1.0 - exp(-_shot.t * 0.22)
	if _subject != null and is_instance_valid(_subject) and dt > 0.0:
		var h: Vector3 = _subject.head()
		_sub_still = _sub_still + dt if h.distance_to(_sub_last) < 0.12 * dt else 0.0
		_sub_last = h
		if h.distance_to(_sub_at) > 0.20 and _sub_still > 0.15:
			_shot_n -= 1
			shot(_args[0], _args[1] if is_instance_valid(_args[1]) else null, _args[2] if is_instance_valid(_args[2]) else null)          # up on their feet: a new picture of them
			return
		if h.distance_to(_sub_at) > 0.20:
			_shot.to = (_shot.to as Vector3).lerp(h + _shot.off, 1.0 - exp(-3.0 * dt))
	var from: Vector3 = _shot.from
	var to: Vector3 = _shot.to
	from += (to - from).normalized() * float(_shot.push) * k * from.distance_to(to)
	# the hand that holds it breathes
	from += Vector3(sin(world._t * 0.7) * 0.006, sin(world._t * 0.9 + 1.0) * 0.005, cos(world._t * 0.6) * 0.004)
	if from.distance_to(to) > 0.05:
		cam.look_at_from_position(from, to)
	cam.fov = lerpf(_shot.fov, _shot.get("fov_to", _shot.fov), smoothstep(0.0, 3.2, _shot.t))
	_show_her(not _shot.has("hide") and from.distance_to(world.player.who.head()) > 0.34)

## A dialogue shot: spk "" = her thoughts, w = who speaks, p = whom she talks with (null = nobody).
func shot(spk: String, w, p) -> void:
	_compose(spk, w, p)
	if _shot.has("fixed"):
		return
	_subject = (w if w != null and spk != "" else world.player).who
	_args = [spk, w, p]
	_sub_at = _subject.head()
	_sub_last = _sub_at
	_sub_still = 0.0
	_shot["off"] = (_shot.to as Vector3) - _sub_at

func _compose(spk: String, w, p) -> void:
	_shot_n += 1
	var her: Vector3 = world.player.who.head()
	var ups := Vector3.UP
	var lying: Array = world.area.spots.get(world._pose_at + "_shot", []) if world._pose == "lying" else []
	if not lying.is_empty() and (spk == "" or w == null or w == world.player):
		_cut(lying[0], lying[1], lying[2])
		_shot["fixed"] = true
		return
	if spk == "" or w == null or p == null or (w == world.player and p == null):
		# her own face, from the front, a little to one side
		var f: Vector3 = world.player.ahead()
		if p != null:
			f = (p.who.head() - her)
			f.y = 0.0
			f = f.normalized()
		var tries: Array = []
		for s in [_side, -_side]:
			var r = f.cross(ups) * s
			tries.append([her + f * 1.05 + r * 0.62 + ups * 0.02, her + r * -0.10 - ups * 0.05, 40.0])
			tries.append([her + f * 0.55 + r * 0.95 + ups * 0.05, her + f * 0.08 - ups * 0.05, 42.0])
			tries.append([her - f * 0.75 + r * 0.55 + ups * 0.18, her + f * 2.0 - ups * 0.10, 52.0])
		_best(tries, her)
		return
	var me: Vector3 = w.who.head()                       # who speaks
	var ear: Vector3 = p.who.head() if w == world.player else her
	var d := me - ear
	d.y = 0.0
	var far := d.length()
	d = d.normalized() if far > 0.05 else world.player.ahead()
	var tries2: Array = []
	for s in [_side, -_side]:
		var r2 = d.cross(ups) * s
		if far < 4.2:
			tries2.append([ear - d * 0.62 + r2 * 0.46 + ups * 0.10, me + r2 * -0.16 - ups * 0.07, clampf(46.0 - far * 4.0, 32.0, 44.0)])    # over the shoulder
		else:
			tries2.append([ear - d * 1.0 + r2 * 0.62 + ups * 0.12, me - ups * 0.25, clampf(150.0 / far, 24.0, 38.0)])
		tries2.append([me - d * 1.15 + r2 * 0.50 + ups * 0.02, me - ups * 0.06, 38.0])
		tries2.append([me - d * 0.80 + r2 * 0.90 + ups * 0.10, me - ups * 0.06, 42.0])
	_best(tries2, me)

func _best(tries: Array, face: Vector3) -> void:
	for q in tries:
		if _clear(face, q[0]) and world.area.is_free((q[0] as Vector3) - Vector3(0, 0.75, 0), 0.12):
			_cut(q[0], q[1], q[2])
			return
	# no room for any of them: as far as the wall lets the first one go
	var q0: Array = tries[0]
	var dir: Vector3 = q0[0] - face
	_cut(face + dir.normalized() * maxf(0.35, _reach(face, dir, dir.length()) - 0.05), q0[1], q0[2] + 8.0)

## Behind her shoulder at the bathroom mirror, then close to the glass.
## First the picture of it (her back, her face in the glass), then the glass itself: her neck, and what is on it.
func at_mirror() -> void:
	var m: Vector3 = world.area.mirror.get("at", world.player.position + Vector3(0, 1.6, -1))
	_cut(Vector3(m.x + 0.44, m.y + 0.02, m.z + 1.12), Vector3(m.x - 0.03, m.y - 0.12, m.z), 36.0, 0.20)
	_shot["then"] = _at_neck
	_shot["until"] = 2.4

func _at_neck() -> Dictionary:
	var m: Vector3 = world.area.mirror.get("at", world.player.position + Vector3(0, 1.6, -1))
	var d := {"from": Vector3.ZERO, "to": Vector3.ZERO, "fov": 30.0, "fov_to": 13.0, "t": 0.0, "push": 0.0}
	d["aim"] = func() -> void:                                                # every frame: she breathes, and the marks move with her
		var at: Vector3 = world.player.who.on_body("neck_01", Vector3(0.026, 1.506, 0.0))
		d.to = Vector3(at.x, at.y, 2.0 * m.z - at.z)                          # where the glass puts it: as far behind as she is in front
		d.from = Vector3(at.x + 0.05, at.y + 0.03, m.z + (at.z - m.z) * 0.62)
	d.aim.call()
	return d

## The last picture: away from a door, slowly, along whichever way is free of trees.
func away_from(door: Vector3) -> void:
	var to := door + Vector3(-0.3, 0.5, 0.0)
	var best := Vector3.ZERO
	var most := -1.0
	for x in [-2.6, -1.6, -3.4, 1.8, 2.8, -0.6, 0.8]:
		var from := door + Vector3(x, 0.7, 6.6)
		var end := from + (from - to) * 0.75
		var near := to + (end - to).normalized() * 1.2
		var side := (end - near).cross(Vector3.UP).normalized() * 0.7
		var free := 1.0
		for o in [Vector3.ZERO, side, -side, side * 2.2, -side * 2.2]:
			free = minf(free, _reach(near + o * 0.6, end + o - near - o * 0.6, 1.0 * near.distance_to(end)) / near.distance_to(end))
		if free > most + 0.02:
			most = free
			best = from
	_cut(best, to, 46.0, -0.75)

func _bed(dt: float) -> void:
	var her: Vector3 = world.player.position
	var q: Array = world.area.spots.get("bed_cam_" + ("lie" if world._pose == "lying" else "sit"), [])
	if q.is_empty():
		_show_her(world._pose != "lying")
		cam.look_at_from_position(her + Vector3(0.0, 1.1, 0.1), her + Vector3(0.3, 2.6, 1.0))
		cam.fov = 66.0
		return
	var sway := Vector3(sin(world._t * 0.8) * 0.010, sin(world._t * 1.3) * 0.008, 0)
	cam.fov = q[2]
	if world._pose == "lying":                                   # through her own eyes
		_show_her(false)
		cam.look_at_from_position(q[0] + sway, q[1])
		_sat = false
		return
	# on the edge of the bed: it floats round her
	var d: Vector3 = (q[1] as Vector3) - (q[0] as Vector3)
	if not _sat:
		_sat = true
		_peek = Vector2.ZERO
		yaw = atan2(d.x, d.z)
		pitch = asin(d.normalized().y)
	var a := ahead()
	var far := _reach(q[1], -a, (d.length() - 0.05) * zoom)
	_show_her(far > 0.55)
	cam.look_at_from_position((q[1] as Vector3) - a * maxf(far, 0.3) + sway, (q[1] as Vector3) + sway)

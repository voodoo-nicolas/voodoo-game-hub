extends Node3D

## Last Shift 3D: the camera. Over Nash's shoulder: mouse, a drag on the right half of the screen or the right
## stick turns it, walls push it in, people in its way fade out. In a locker it looks out through the slats; the
## first attack has a shot of its own (shot_to / shot_back).

const DIST := 2.05
const HIGH := 1.52
const SHOULDER := 0.42
const FOV := 66.0

var view                        # last_shift2_view.gd
var cam: Camera3D
var yaw := 0.0                  # 0 looks to +z (south on the map)
var pitch := -0.10
var aiming := 0.0               # 0..1: over the shoulder, closer
var shake := 0.0
var close := false              # it stands in Nash's own head: he is not drawn
var idle := 9.0                 # seconds since the player last turned it
var _pivot := Vector3.INF
var _dist := 1.6
var _shot := {}                 # {"from", "to", "k", "want"}
var _hid := false

func _ready() -> void:
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 140.0
	cam.fov = FOV
	add_child(cam)
	cam.make_current()

func ahead() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))

## The way it looks on the map (the 2D simulation's x, y).
func ahead2() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))

## A push of the stick (x right, y down = back) as a direction on the map; keeps its strength.
func to_map(d: Vector2) -> Vector2:
	var f := ahead2()
	return Vector2(-f.y, f.x) * d.x - f * d.y

func turn(dy: float, dp: float) -> void:
	yaw = wrapf(yaw + dy, -PI, PI)
	pitch = clampf(pitch + dp, -0.95, 0.75)
	idle = 0.0

func snap(dir: Vector2) -> void:
	yaw = atan2(dir.x, dir.y)
	pitch = -0.10
	_pivot = Vector3.INF
	_dist = 1.2
	_shot = {}

func shot_to(from: Vector3, to: Vector3) -> void:
	_shot = {"from": from, "to": to, "k": 0.0, "want": 1.0}

func shot_back() -> void:
	if not _shot.is_empty():
		_shot.want = 0.0

func in_shot() -> bool:
	return not _shot.is_empty()

func tick(dt: float) -> void:
	idle += dt
	var w = view.world
	var n = w.nash
	var at: Vector3 = view.nash_at
	var inside: bool = n.in_locker and w.hide_prop != null and is_instance_valid(w.hide_prop)
	var pos: Vector3
	var dir := ahead()
	var fov := FOV
	if inside:
		var r: Rect2 = w.hide_prop.rect_px()
		var c := r.get_center() / 32.0
		var out := Vector2(at.x, at.z) - c
		var fy: float = view.furniture.facing(w.hide_prop.data.rect, "locker")
		out = Vector2(sin(fy), cos(fy))
		if not _hid:
			yaw = fy
			pitch = 0.0
		var off := clampf(angle_difference(fy, yaw), -0.9, 0.9)
		yaw = wrapf(fy + off, -PI, PI)
		pitch = clampf(pitch, -0.35, 0.35)
		dir = ahead()
		pos = Vector3(c.x + out.x * 0.17, 1.62, c.y + out.y * 0.17)
		_pivot = Vector3.INF
		fov = 74.0
	else:
		var want := at + Vector3(0, HIGH, 0)
		if _pivot == Vector3.INF or _pivot.distance_to(want) > 3.0:
			_pivot = want
		_pivot = _pivot.lerp(want, 1.0 - exp(-16.0 * dt))
		# with nobody turning it, it swings round behind him while he walks
		if idle > 1.3 and n.velocity.length() > 20.0 and not view.mouse_look:
			var to := atan2(n.velocity.x, n.velocity.y)
			var off := angle_difference(yaw, to)
			if absf(off) < 2.2:
				yaw = wrapf(yaw + off * dt * 1.1, -PI, PI)
			pitch = lerpf(pitch, -0.10, dt * 0.6)
		dir = ahead()
		var r3 := dir.cross(Vector3.UP).normalized()
		var side: Vector3 = _pivot + r3 * _reach(_pivot, r3, lerpf(SHOULDER, 0.50, aiming))
		var full := lerpf(DIST, 1.15, aiming)
		var room := _reach(side, (-dir + Vector3(0, 0.05, 0)).normalized(), full)
		_dist = minf(room, lerpf(_dist, room, 1.0 - exp(-5.0 * dt)))
		pos = side - dir * _dist
		fov = lerpf(FOV, 50.0, aiming) + clampf((n.velocity.length() - 100.0) / 50.0, 0.0, 1.0) * 3.0
		if _dist < 0.55:
			pos = _pivot + r3 * 0.05 + Vector3(0, 0.08, 0)
	_hid = inside
	close = (inside or _dist < 0.55) and _shot.is_empty()
	var q := Basis.looking_at(dir, Vector3.UP)
	if not _shot.is_empty():
		_shot.k = move_toward(_shot.k, _shot.want, dt / 1.0)
		if _shot.k <= 0.0 and _shot.want <= 0.0:
			_shot = {}
		else:
			var k := smoothstep(0.0, 1.0, float(_shot.k))
			var q2 := Basis.looking_at(_shot.to - _shot.from, Vector3.UP)
			pos = pos.lerp(_shot.from, k)
			q = q.slerp(q2, k)
			fov = lerpf(fov, 52.0, k)
	cam.global_transform = Transform3D(q, pos)
	cam.fov = lerpf(cam.fov, fov, 1.0 - exp(-9.0 * dt))
	if shake > 0.0:
		var t: float = w._clock
		cam.position += (q.x * sin(t * 61.0) + q.y * sin(t * 53.0 + 1.7)) * shake * 0.011
		cam.rotate_object_local(Vector3.BACK, sin(t * 47.0) * shake * 0.0022)

## How far a small ball gets from a towards dir before a wall stops it.
func _reach(a: Vector3, dir: Vector3, ln: float) -> float:
	var space := cam.get_world_3d().direct_space_state
	if space == null:
		return ln
	var s := SphereShape3D.new()
	s.radius = 0.14
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, a)
	q.motion = dir * ln
	q.collision_mask = 1
	var r := space.cast_motion(q)
	return ln * r[0] if r.size() > 0 else ln

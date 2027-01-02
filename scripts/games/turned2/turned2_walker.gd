extends CharacterBody3D

## Turned (3D): somebody who moves about: a turned2_person.gd on a capsule that slides along walls. The world
## (turned2_world.gd) drives her, the follower and the shopkeeper; townsfolk look after themselves in tick().

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Person = preload("res://scripts/games/turned2/turned2_person.gd")
const Area = preload("res://scripts/games/turned2/turned2_area.gd")

const L_WALL := 1
const L_PEOPLE := 4

var id := ""                    # id in turned2_text.gd NPC_LINES ("" = nobody to talk to)
var who: Person
var area: Area
var yaw := 0.0
var speed := 0.0                # how fast it really moved last frame
var knows := 0                  # 0 unaware, 1 suspects, 2 knows
var stare := false
var afraid := false
var seated := false
var goes := false              # sent somewhere: he does not stop because she is near (they would block each other for good)
var clue := ""                  # a journal line you get by talking to him
var path := PackedVector3Array()
var lead := Callable()           # somebody else moves the feet: turned2_folk.gd (walker, dt, her, does her neck show)
var _target := 1
var _wait := 0.0
var _talk := 0.0
var _home := 0.0
var _own := ""                  # the clip it stands in

func set_up(glb: String, level: int, mats, p_area: Area, solid_people := true) -> void:
	area = p_area
	name = "W_" + glb
	collision_layer = L_PEOPLE if solid_people else 0
	collision_mask = L_WALL
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.36
	c.shape = cap
	c.position.y = 0.95
	add_child(c)
	who = Person.new()
	add_child(who)
	who.set_up(glb, level, mats)

func put(p: Vector3, p_yaw: float) -> void:
	position = p
	yaw = p_yaw
	_home = p_yaw
	rotation.y = p_yaw
	speed = 0.0

func stand(clip: String) -> void:
	_own = clip
	if clip != "":
		who.idle_clip = clip
	who.walk_at(0.0)

func ahead() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

## Turns towards a direction, smoothly.
func face_dir(d: Vector3, dt: float, rate: float = 8.0) -> void:
	if Vector2(d.x, d.z).length() < 0.01:
		return
	yaw = lerp_angle(yaw, atan2(d.x, d.z), 1.0 - exp(-rate * dt))
	rotation.y = yaw

func face(p: Vector3, dt: float = 1.0, rate: float = 60.0) -> void:
	face_dir(p - position, dt, rate)

## Moves by v for dt, sliding along what is in the way; returns the metres really walked.
func step(v: Vector3, dt: float) -> float:
	var was := position
	var left := Vector3(v.x, 0, v.z) * dt
	for i in 4:
		if left.length() < 0.0001:
			break
		var hit := move_and_collide(left, false, 0.012)
		if hit == null:
			break
		var n := hit.get_normal()
		n.y = 0.0
		if n.length() < 0.05:
			break
		left = hit.get_remainder().slide(n.normalized())
		left.y = 0.0
	var gone := Vector2(position.x - was.x, position.z - was.z).length()
	var gy := area.ground(position) if area != null else 0.0
	position.y = move_toward(was.y, gy, maxf(absf(gy - was.y) * 12.0, 0.4) * dt)
	speed = gone / maxf(dt, 0.0001)
	return gone

func stop() -> void:
	speed = 0.0
	who.walk_at(0.0)

func talk_to(p: Vector3, seconds: float = 3.4) -> void:
	_talk = seconds
	if not seated:
		who.idle_clip = "Idle_Talking_Loop"
		who.walk_at(0.0)
	else:
		who.play("Sitting_Talking_Loop")
	who.look(p + Vector3(0, 1.45, 0))

func quiet() -> void:
	_talk = 0.0
	if seated:
		who.play("Sitting_Idle_Loop")
	else:
		who.idle_clip = _own if _own != "" else "Idle_Loop"
		if speed < 0.08:
			who.walk_at(0.0)              # (else he goes on talking with his hands: nobody else tells him to stand, owner 2027-01-02)

## Somebody who is led (the companion): only his own talking ends by itself.
func hush(dt: float) -> void:
	if _talk > 0.0:
		_talk -= dt
		if _talk <= 0.0:
			quiet()

## One frame of a townsman's own life. her: the player's walker; exposed: her neck shows.
func tick(dt: float, her: Node3D, exposed: bool) -> void:
	var to_her := her.position - position
	var d := to_her.length()
	if _talk > 0.0:
		_talk -= dt
		if not seated:
			face_dir(to_her, dt, 6.0)
			who.walk_at(0.0)
		if _talk <= 0.0:
			quiet()
		return
	if lead.is_valid():
		lead.call(self, dt, her, exposed)
		return
	var eyes: Vector3 = her.position + Vector3(0, 1.48, 0)
	if afraid or (stare and d < T.f("npc.stare_range_m")):
		who.look(eyes)
		if not seated and not path.size() > 1:
			face_dir(to_her, dt, 3.0)
	elif d < T.f("npc.glance_range_m") and (exposed or knows > 0):
		who.look(eyes)
	else:
		who.look(Vector3.INF)
		if not seated and path.size() < 2:
			face_dir(Vector3(sin(_home), 0, cos(_home)), dt, 2.0)
	if path.size() < 2:
		return
	if _wait > 0.0:
		_wait -= dt
		stop()
		return
	var goal := path[_target]
	var dir := goal - position
	dir.y = 0.0
	if dir.length() < 0.15:
		_target = (_target + 1) % path.size()
		_wait = 0.0 if path.size() > 2 else 1.8
		return
	dir = dir.normalized()
	var ahead_p := position + dir * T.f("npc.blocked_range_m")
	if not goes and ahead_p.distance_to(her.position) < 0.75:
		stop()
		return
	face_dir(dir, dt, 5.0)
	step(dir * T.f("npc.walk_speed"), dt)
	who.walk_at(T.f("npc.walk_speed"))

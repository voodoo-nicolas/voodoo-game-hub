extends RefCounted

## Turned (3D): she feeds on the man who sleeps on the bench (docs/turned2/PHASE2_SCRIPT.md, scene 16B). It is the struggle of
## turned2_gaze.gd the other way round: we see through her eyes, the view is pulled to his neck, harder and harder, and the player
## has to tear it away and keep it away for a moment (mouse, finger, stick, arrows, or A again and again). In time: he lives.
## Too late: he does not. The Blood bar fills while she drinks.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")

const LINES := [["s16B_6", 0.4], ["s16B_7", 3.6], ["s16B_8", 6.6], ["s16B_9", 9.7]]

var world
var on := false
var k := 0.0                   # 0 she has only begun ... 1 it is too late
var v := Vector2.ZERO          # yaw and pitch of the view
var free := 0.0                # seconds she has looked away
var _push := Vector2.ZERO
var _t := 0.0
var _said := 0
var _beat := 0.0
var _from := 0.0
var victim = null             # somebody else than the man on the bench (turned2_bite.gd): their figure ...
var _lines: Array = LINES
var _over := Callable()       # ... who is told how it ended: true = they live
var _side := Vector3.ZERO     # from the neck towards her

func _init(p_world) -> void:
	world = p_world

func stop() -> void:
	on = false
	victim = null

## A stranger: she stands behind them, or beside somebody who sleeps.
func begin_on(n, lines: Array, over: Callable) -> void:
	victim = n
	_lines = lines
	_over = over
	var d: Vector3 = world.player.position - n.position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.05 else -n.ahead()
	_side = d.rotated(Vector3.UP, 0.75 if d.cross(n.ahead()).y > 0.0 else -0.75)      # over the shoulder that is nearer
	begin()

## Torn away before the end: somebody has come.
func let_go() -> void:
	on = false
	victim = null
	world.hud.a_label = ""
	world.hud.clear_caption()
	world.mode = "play"
	world.rig.free_look()

func begin() -> void:
	on = true
	k = 0.0
	free = 0.0
	_t = 0.0
	_said = 0
	_beat = 0.0
	_push = Vector2.ZERO
	_from = world.engine.blood
	v = _angles(neck())
	world.mode = "feed"
	for n in world._npcs:                                  # the round of the lamplighter waits
		if not n.seated:
			n.stop()
	world.engine.sneaking = false
	world.hud.prompt_at = Vector3.INF
	world.hud.a_label = ""
	world.hud.clear_caption()
	world.rig._subject = null
	world.rig._mode = "shot"
	world.rig._shot = {"from": eye(), "to": neck(), "fov": T.f("feed.fov"), "t": 0.0, "push": 0.0, "fixed": true, "hide": true, "aim": _aim}

func neck() -> Vector3:
	if victim != null:
		return victim.who.on_body("neck_01", Vector3(0, 1.482, 0.0)).lerp(victim.who.head(), 0.42) + _side * 0.055
	var s = world.speaker("sleeper")
	if s == null:
		return world.area.spots["sleeper"][0] + Vector3(0, 1.1, 0)
	# the bare side of it, between the collar and the ear: his head hangs away from her
	return s.who.on_body("neck_01", Vector3(-0.052, 1.482, 0.012)).lerp(s.who.head(), 0.5) + Vector3(0, 0, 0.05)

## She bends down over his shoulder; the longer, the closer.
func eye() -> Vector3:
	var near := smoothstep(0.0, 1.2, _t) * 0.65 + 0.35 * k
	if victim != null:
		return neck() + (_side * 0.52 + Vector3(0, 0.27, 0)).lerp(_side * 0.23 + Vector3(0, 0.12, 0), near)
	return neck() + Vector3(0.02, 0.30, 0.48).lerp(Vector3(0.10, 0.13, 0.21), near)

func turn(d: Vector2) -> void:
	_push += d

func _angles(p: Vector3) -> Vector2:
	var d := (p - eye()).normalized()
	return Vector2(atan2(d.x, d.z), asin(clampf(d.y, -1.0, 1.0)))

func _aim() -> void:
	var from := eye()
	world.rig._shot.from = from
	world.rig._shot.to = from + Vector3(sin(v.x) * cos(v.y), sin(v.y), cos(v.x) * cos(v.y)) * 2.0
	world.rig._shot.fov = lerpf(T.f("feed.fov"), T.f("feed.fov_near"), k)

## How far she has torn the view away: radians from his neck.
func off() -> float:
	var d := v - _angles(neck())
	return Vector2(wrapf(d.x, -PI, PI) * cos(v.y), d.y).length()

func tick(dt: float) -> void:
	if not on:
		return
	_t += dt
	k = clampf(_t / T.f("feed.too_late_s"), 0.0, 1.0)
	var at := _angles(neck())
	v.x = at.x + wrapf(v.x - at.x, -PI, PI)
	v += _push
	_push = Vector2.ZERO
	var up := -1.0 if world.rig.invert_y else 1.0
	var j: Vector2 = world.hud.look_stick()
	v += Vector2(-j.x, -j.y * up) * T.f("feed.stick") * dt * world.rig.speed
	var d: Vector2 = world._input_dir()
	v += Vector2(-d.x, -d.y) * T.f("feed.stick") * dt
	var pull := lerpf(T.f("feed.pull_min"), T.f("feed.pull_max"), k) * (0.7 + 0.6 * pow(0.5 + 0.5 * sin(_t * TAU / T.f("feed.wave_s")), 2.0))
	v += (at - v).limit_length(pull * dt)
	v = at + (v - at).limit_length(T.f("feed.away_rad") * 1.45)
	v.y = clampf(v.y, -1.4, 1.2)
	world.engine.blood = lerpf(_from, world.engine.max_blood, smoothstep(0.0, 1.0, _t / T.f("feed.full_s")))
	while _said < _lines.size() and _t > _lines[_said][1]:
		world.hud.say(Text.DIALOGUE[_lines[_said][0]], "inner", "", 2.7)
		_said += 1
	_beat -= dt
	if _beat <= 0.0:                                       # it is his heart she hears: slower, and then a step is missing
		_beat = lerpf(0.85, 2.1, k)
		TSfx.play(world, "heartbeat", lerpf(-3.0, -13.0, k), lerpf(1.0, 0.8, k))
	var can: bool = _t > T.f("feed.can_stop_s")
	world.hud.a_label = "tear" if can else ""
	world.hud.a_active = can
	free = free + dt if can and off() > T.f("feed.away_rad") else maxf(0.0, free - dt * 2.0)
	if free >= T.f("feed.hold_s"):
		_end("fed_lives")
	elif k >= 1.0:
		_end("fed_dies")

## A: she pulls herself a little further away.
func press() -> void:
	if not on or _t <= T.f("feed.can_stop_s"):
		return
	var d := v - _angles(neck())
	_push += (d.normalized() if d.length() > 0.05 else Vector2(0.75, 0.65)) * T.f("feed.press_rad")
	world.rig.shake = maxf(world.rig.shake, 0.35)

func _end(scene: String) -> void:
	on = false
	world.hud.a_label = ""
	world.hud.clear_caption()
	world.mode = "play"
	if victim != null:
		victim = null
		_lines = LINES
		world.rig.free_look()
		_over.call(scene == "fed_lives")
		return
	world.start_dialogue(scene)
	world.save_game()                                      # which of the two it was stays

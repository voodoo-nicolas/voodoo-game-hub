extends RefCounted

## Turned (3D): she kneels beside the wounded man and tries to listen (docs/turned2/PHASE1_SCRIPT.md, scene 11). We see
## through her eyes. The view slides down to his wounds by itself, in waves, harder the longer it goes on; the mouse, a
## finger, a stick or the arrows pull it back to his mouth. Only while she looks at his face does she hear him. Look at
## the blood too long and she no longer decides (hunter_feed); hear him out and she can give him the aloe (hunter_fight).

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")

const LINES := ["s11_9", "s11_10", "s11_11", "s11_12", "s11_13", "s11_14", "s11_15", "s11_16", "s11_17"]
const THOUGHTS := ["s11_20", "s11_21", "s11_22", "s11_23", "s11_24", "s11_25"]
const NOTES := {"s11_10": "coat_his", "s11_14": "watch_why"}      # what she remembers of it, once she has heard it

var world
var on := false
var desire := 0.0              # 0 herself ... 1 the thirst decides
var line := 0                  # the line he is saying
var on_face := true
var on_blood := false
var asking := false            # he has said it all: the aloe
var v := Vector2.ZERO          # yaw and pitch of the view
var _push := Vector2.ZERO
var _t := 0.0
var _heard := 0.0
var _off := 0.0
var _shown := ""
var _called := 0
var _call_now := false
var _gap := 0.0
var _thought := 0
var _beat := 0.0

func _init(p_world) -> void:
	world = p_world

func stop() -> void:
	on = false

func begin() -> void:
	on = true
	desire = 0.12
	asking = false
	line = 0
	while line < LINES.size() and world.engine.has_flag("heard_%d" % (line + 1)):       # Resume: he does not begin again
		line += 1
	asking = line >= LINES.size()
	_t = 0.0
	_heard = 0.0
	_off = 0.0
	_shown = ""
	_gap = 0.9
	_call_now = false
	_push = Vector2.ZERO
	on_face = true
	on_blood = false
	v = _angles(world.act2.mouth_at())
	world.mode = "gaze"
	world.hud.prompt_at = Vector3.INF
	world.hud.a_label = ""
	world.rig._subject = null
	world.rig._mode = "shot"
	world.rig._shot = {"from": eye(), "to": world.act2.mouth_at(), "fov": T.f("gaze.fov"), "t": 0.0, "push": 0.0, "fixed": true, "hide": true, "aim": _aim}

## Turned by the player: yaw and pitch, radians.
func turn(d: Vector2) -> void:
	_push += d

func eye() -> Vector3:
	var base: Vector3 = world.area.spots["eye"][0]
	return base.lerp(world.act2.blood_at() + Vector3(0, 0.34, -0.10), 0.42 * smoothstep(0.15, 1.0, desire))

func _angles(p: Vector3) -> Vector2:
	var d := (p - eye()).normalized()
	return Vector2(atan2(d.x, d.z), asin(clampf(d.y, -1.0, 1.0)))

func _aim() -> void:
	var from := eye()
	world.rig._shot.from = from
	world.rig._shot.to = from + Vector3(sin(v.x) * cos(v.y), sin(v.y), cos(v.x) * cos(v.y)) * 2.0
	world.rig._shot.fov = lerpf(T.f("gaze.fov"), T.f("gaze.fov_near"), desire)

func tick(dt: float) -> void:
	if not on:
		return
	_t += dt
	var face := _angles(world.act2.mouth_at())
	var blood := _angles(world.act2.blood_at())
	# her own will
	v += _push
	_push = Vector2.ZERO
	var j: Vector2 = world.hud.look_stick()
	var up := -1.0 if world.rig.invert_y else 1.0
	v += Vector2(-j.x, -j.y * up) * T.f("gaze.stick") * dt * world.rig.speed
	var d: Vector2 = world._input_dir()
	v += Vector2(-d.x, -d.y) * T.f("gaze.stick") * dt
	# and the other one
	var worn := clampf(maxf(desire, 0.8 * line / LINES.size()), 0.0, 1.0)
	var pull := lerpf(T.f("gaze.pull_min"), T.f("gaze.pull_max"), worn) * (0.55 + 0.9 * pow(0.5 + 0.5 * sin(_t * TAU / T.f("gaze.wave_s")), 2.0))
	if _t > 1.2:
		v += (blood - v).limit_length(pull * dt)
	var mid := (face + blood) * 0.5
	v = mid + (v - mid).limit_length((face - blood).length() * 0.5 + 0.13)
	on_face = (v - face).length() < T.f("gaze.face_rad") * (1.35 if on_face else 1.0)
	on_blood = not on_face and (v - blood).length() < T.f("gaze.blood_rad")
	# it never settles quite, and less and less the longer he talks (balance: quick to slow players hear him out, and feel it)
	var rest := lerpf(T.f("gaze.rest_from"), T.f("gaze.rest_to"), float(line) / LINES.size())
	if on_face:
		desire = move_toward(desire, rest, dt * T.f("gaze.calm_per_s") * (1.0 - T.f("gaze.calm_tired") * worn))
	else:
		desire = minf(desire + dt * T.f("gaze.want_per_s") * (1.0 if on_blood else T.f("gaze.want_between")), 1.0)
	_listen(dt)
	_beat -= dt
	if _beat <= 0.0:
		_beat = lerpf(1.15, 0.46, desire)
		TSfx.play(world, "heartbeat", lerpf(-14.0, -4.0, desire))
	world.hud.a_label = "aloe" if asking else ""
	world.hud.a_active = asking
	if desire >= 1.0:
		_end("hunter_feed")

func _him(id: String, seconds: float) -> void:
	world.hud.say(Text.DIALOGUE[id], "speech", Text.SPEAKERS["wounded"], seconds)

func _need(id: String) -> float:
	return maxf(2.6, world.tr(Text.DIALOGUE[id]).length() * T.f("gaze.seconds_per_char"))

func _listen(dt: float) -> void:
	if on_face:
		if _off > T.f("gaze.lost_s"):
			_heard = 0.0                                   # that one she has missed: he begins it again
		_off = 0.0
		_call_now = false
		if asking:
			return
		_gap -= dt
		if _gap > 0.0:
			return
		var id: String = LINES[line]
		if _shown != id:
			_shown = id
			_him(id, _need(id) - _heard + 1.2)
		_heard += dt
		if _heard >= _need(id):
			world.engine.set_flag("heard_%d" % (line + 1))
			if NOTES.has(id):
				world._add_journal(NOTES[id])
			line += 1
			_heard = 0.0
			_gap = 0.45
			asking = line >= LINES.size()
		return
	_off += dt
	if _shown != "" and _off > 0.30:                       # his voice goes away
		_shown = ""
		world.hud.clear_caption()
	if _off > T.f("gaze.lost_s") and not _call_now:
		_call_now = true
		_him("s11_18" if _called == 0 else "s11_19", 2.6)
		_called += 1
		_gap = 0.2
	elif _thought < THOUGHTS.size() and desire > 0.22 + 0.125 * _thought and _off > 0.7 and not world.hud.caption_busy():
		world.hud.say(Text.DIALOGUE[THOUGHTS[_thought]], "inner", "", 2.4)
		_thought += 1

func press() -> void:
	if on and asking:
		_end("hunter_fight")

func _end(scene: String) -> void:
	on = false
	world.hud.a_label = ""
	world.hud.clear_caption()
	world.mode = "play"
	world.start_dialogue(scene)
	world.save_game()                                      # the choice is made for good

extends Node

## Wave Kings: what the boats sound like. The sounds are made by tools/wave_kings_sounds.py (games/wave_kings/sfx/); this
## node mixes them from the boats' state every frame, so nothing in the race engine knows about sound.
## - A Voice per person on this device: five engine loops crossfaded by revs (idle / low / mid / high, and "off" for a
##   closed throttle), a turbine whistle on a hydroplane; the hull hissing, chop slapping, the spray of a power turn,
##   rapids, wind, people on the shore. In the air the engine screams and the water is silent.
## - The other boats: one engine loop and one water loop each, placed in the 3D world. Only the NEAR_MAX closest play.
## Everything runs on the SFX bus at the player's "game" volume, and stops with the race.

const DIR := "res://games/wave_kings/sfx/"
## Firing frequency (Hz) each loop was made at: tools/wave_kings_sounds.py LOOPS.
const REF := {"engine_idle": 30.0, "engine_low": 62.0, "engine_mid": 112.0, "engine_high": 186.0}
const REF_OFF := 96.0
const FIRE_IDLE := 30.0
const FIRE_TOP := 192.0
const LOOPS := ["engine_idle", "engine_low", "engine_mid", "engine_high", "engine_off", "turbine", "hull", "slap", "spray", "rapids", "wind", "crowd"]
const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const SoundLib = preload("res://scripts/games/wave_kings/sound_lib.gd")
const NEAR_MAX := 3
const NEAR_FAR := 55.0     # metres: further than this a rival is not heard
const OWN_DB := -9.0
const RIVAL_DB := -7.0
## A hydroplane sings, a jet boat barks, a speedboat growls.
const HULL_PITCH := {"speed": 0.92, "hydro": 1.24, "jet": 1.08}
const BOAT_PITCH := {"varnish": 0.86, "shark": 0.94, "bull": 0.88, "duck": 1.2, "bolt": 1.06, "bones": 0.95}

var game
var voices: Array = []       # Voice, one per person on this device
var rivals: Array = []       # Rival, one per other boat
var on := false
var _streams := {}
var hush := 0.0          # 0 = racing, 1 = silent under the result card
var _pop_t := 0.0
var _wall_t := 0.0
var _take := 0

static func _load(name: String, loop: bool) -> AudioStream:
	var path := DIR + name + ".ogg"
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	if loop and s is AudioStreamOggVorbis:
		s = s.duplicate()
		s.loop = true
	return s

func _ready() -> void:
	for n in LOOPS:
		_streams[n] = _load(n, true)
	for n in ["nitro", "backfire_1", "backfire_2", "backfire_3", "splash", "whoosh", "land", "crash", "brush", "cheer", "beep", "beep_go", "chime", "thud"]:
		_streams[n] = _load(n, false)

func bus() -> String:
	return "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"

## A new race: a voice for everyone who drives on this device, a place in the world for the rest.
func start(mine: Array) -> void:
	stop()
	hush = 0.0
	for v in voices:
		v.free_players()
	voices.clear()
	rivals.clear()    # their players were children of the old race's boats
	for id in mine:
		var v := Voice.new()
		v.setup(self, int(id), 0.0 if mine.size() == 1 else -3.0)
		voices.append(v)
	for k in game.engine.boats:
		if not (k.id in mine):
			var r := Rival.new()
			r.setup(self, k.id, game.world.boats[k.id])
			rivals.append(r)
	on = true

var _storm: AudioStreamPlayer = null      # rain and thunder, on the course that has them

func stop() -> void:
	on = false
	if _storm != null and is_instance_valid(_storm):
		_storm.queue_free()
	_storm = null
	for v in voices:
		v.silence()
	for r in rivals:
		r.silence()

func _extra():
	if get_node_or_null("/root/Sfx") == null:
		return null
	var s = get_node_or_null("/root/Settings")
	return s.group_db("game") if (s and s.has_method("group_db")) else 0.0

## Every frame of a race (the game calls it). `ending`: the result card is up, everything dies away.
func frame(dt: float, ending: bool = false) -> void:
	if voices.is_empty():
		return
	on = true
	if _storm == null and game.world.light != null and bool(game.world.light.mood.get("storm", false)):
		_storm = SoundLib.loop(self, "weather/thunder_rain", -9.0)
	hush = move_toward(hush, 1.0 if ending else 0.0, dt * 0.7)
	if hush >= 1.0:
		for v in voices:
			v.silence()
		for r in rivals:
			r.silence()
		return
	var extra = _extra()
	if extra == null:
		for v in voices:
			v.silence()
		for r in rivals:
			r.silence()
		return
	_pop_t -= dt
	_wall_t -= dt
	extra = float(extra) - 30.0 * hush
	for v in voices:
		v.frame(dt, float(extra))
	# the closest rivals only
	var me = game.engine.boat(voices[0].id) if not voices.is_empty() else null
	if me == null:
		return
	var order: Array = []
	for r in rivals:
		r.away = me.pos.distance_to(game.engine.boat(r.id).pos)
		order.append(r)
	order.sort_custom(func(a, b): return a.away < b.away)
	for i in order.size():
		order[i].frame(dt, float(extra), me, i < NEAR_MAX)

func shot(name: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and _streams.get(name) != null:
		sfx.play_stream(_streams[name], db, pitch, "game")

## A boost of any kind: `power` 0..1.
func nitro(power: float) -> void:
	shot("nitro", lerpf(-9.0, -3.0, power), lerpf(1.22, 0.95, power) * randf_range(0.97, 1.03))

func backfire(db: float = -8.0) -> void:
	if _pop_t > 0.0:
		return
	_pop_t = 0.7
	_take = (_take + 1 + randi() % 2) % 3
	shot(["backfire_1", "backfire_2", "backfire_3"][_take], db, randf_range(0.9, 1.12))

## Rubbing along a barrier reports a knock every step: one sound a quarter of a second is enough.
func may_knock() -> bool:
	if _wall_t > 0.0:
		return false
	_wall_t = 0.25
	return true

func pitch_of(id: int) -> float:
	return float(HULL_PITCH[str(game.engine.boat(id).type)]) * float(BOAT_PITCH.get(str(game.world.look_of(id).boat), 1.0))

## How much of the crowd this boat hears, 0..1: they stand at the start and the finish.
func crowd_near(k) -> float:
	var tr: Dictionary = game.engine.track
	var n := float(tr.n)
	var d: float = minf(fposmod(k.s, n), n - fposmod(k.s, n))
	if bool(tr.get("way", false)):
		d = minf(absf(k.s), absf(k.s - float(tr.get("fin", 0))))
	return clampf(1.0 - d / 110.0, 0.0, 1.0)

## How loud the water is under this hull: [hiss, slaps, spray, rapids], 0..1. (The rapids are heard from the air too.)
func water(k) -> Array:
	var white: float = 0.0 if k.gone else clampf(Tracks.val(game.engine.track, k.s, 4) * 1.3, 0.0, 1.0)
	for w in game.engine.track.whirls:
		white = maxf(white, 0.8 * clampf(1.0 - k.pos.distance_to(w.pos) / 45.0, 0.0, 1.0))
	if k.air or k.gone or k.crash_t > 0.0:
		return [0.0, 0.0, 0.0, white]
	var speed: float = clampf(absf(k.f) / maxf(k.top, 1.0), 0.0, 1.2)
	var run := clampf(speed * 1.25, 0.0, 1.0)
	return [run * (0.7 + 0.3 * clampf(-k.trim, 0.0, 1.0)), clampf(k.rattle * 1.4, 0.0, 1.0) * run, clampf(maxf(k.slide, 0.5 * absf(k.in_steer) * speed), 0.0, 1.0) * run, white]

## The revs of one engine, 0 (idle) to about 1.25 (flat out with nitro), and how open its throttle is.
class Revs:
	var rpm := 0.0
	var load_ := 0.0
	var phase := randf()
	var lifted := false     # let go of the throttle at high revs in this frame
	var steady := 0.0       # 0..1: how long the note has stood still (the ear tires of it: it steps back)
	var _was_gas := false

	func step(k, e, dt: float, blips: bool) -> void:
		lifted = false
		var want := 0.0
		var gas: bool = k.in_gas or k.boosting
		var rate := 14.0
		var ms := Time.get_ticks_msec() * 0.001
		if e.t < 0.0:
			# on the grid: the throttle revs it up freely; drivers without a hand on it blip it
			var beat := fposmod(-e.t * 1.05 + phase * 0.5, 1.0)
			gas = k.in_gas or (blips and e.t > -3.1 and beat < 0.36)
			var by_hand: bool = k.human and (k.rev > 0.13 or not blips)
			want = 0.86 + 0.07 * signf(sin(ms * 75.0)) if gas else 0.02
			rate = 6.5 if gas else 4.0
			if by_hand:      # what you hear is what the rev counter shows
				want = maxf(0.0, (k.rev - 0.12) / 0.88 * 1.05) + (0.06 * signf(sin(ms * 75.0)) if k.rev > 0.97 else 0.0)
				rate = 14.0
		else:
			want = clampf(e.revs_of(k), 0.05, 1.15)
			if k.air:
				want = 1.05 + 0.03 * signf(sin(ms * 70.0)) if gas else 0.4      # the propeller out of the water
			elif not gas:
				want *= 0.86
			want -= 0.05 * absf(k.in_steer) + 0.3 * clampf(k.grade, -0.25, 0.25)
			want += 0.018 * sin(ms * 2.3 + phase * 6.0) + 0.012 * sin(ms * 5.1 + phase * 11.0)
			if k.boosting:
				want = minf(want + 0.12, 1.2)
			if k.stall_t > 0.0:      # it coughs
				want = 0.1 + 0.22 * maxf(0.0, sin(ms * 21.0))
			if k.crash_t > 0.0:
				want = 0.05
				gas = false
			if k.rattle > 0.2 and not k.air:      # it bites and lets go from wave to wave
				want += 0.08 * k.rattle * sin(ms * 13.0 + phase * 9.0)
		steady = move_toward(steady, 1.0 if absf(want - rpm) < 0.05 and e.t > 0.0 else 0.0, dt * (0.4 if absf(want - rpm) < 0.05 else 3.0))
		rpm = lerpf(rpm, want, 1.0 - exp(-rate * dt))
		lifted = _was_gas and not gas and rpm > 0.68 and k.crash_t <= 0.0
		_was_gas = gas
		load_ = move_toward(load_, 1.0 if gas else 0.0, dt * (9.0 if gas else 6.0))

	func fire() -> float:
		return lerpf(FIRE_IDLE, FIRE_TOP, rpm)

class Voice:
	var a
	var id := 0
	var trim := 0.0
	var revs := Revs.new()
	var p := {}              # loop name -> AudioStreamPlayer
	var gains := {}
	var quiet := 0.0         # 1 once the race is over for this boat

	func setup(audio, boat_id: int, trim_db: float) -> void:
		a = audio
		id = boat_id
		trim = trim_db
		for n in LOOPS:
			var pl := AudioStreamPlayer.new()
			pl.bus = a.bus()
			pl.stream = a._streams[n]
			a.add_child(pl)
			p[n] = pl
			gains[n] = 0.0

	func free_players() -> void:
		for n in p:
			p[n].queue_free()
		p.clear()

	func silence() -> void:
		for n in p:
			gains[n] = 0.0
			if p[n].playing:
				p[n].stop()

	func _mix(n: String, gain: float, pitch: float, db: float) -> void:
		var pl: AudioStreamPlayer = p[n]
		gains[n] = gain
		if gain < 0.004 or pl.stream == null:
			if pl.playing:
				pl.stop()
			return
		pl.volume_db = linear_to_db(gain) + db
		pl.pitch_scale = clampf(pitch, 0.25, 4.0)
		if not pl.playing:
			pl.play(randf() * 0.8)

	func frame(dt: float, extra: float) -> void:
		var e = a.game.engine
		var k = e.boat(id)
		revs.step(k, e, dt, bool(a.game.prefs.auto_gas))
		if revs.lifted:
			a.backfire(-9.0)
		quiet = move_toward(quiet, 1.0 if k.finished else 0.0, dt * 0.5)
		var db: float = OWN_DB + trim + extra - 15.0 * quiet - 4.0 * revs.steady
		var fire := revs.fire()
		var cp: float = a.pitch_of(id)
		var open := 0.35 + 0.65 * revs.load_
		# each loop is loudest at its own revs; neighbours blend so the sum stays level
		var names := REF.keys()
		for i in names.size():
			var here := log(fire)
			var mid := log(float(REF[names[i]]))
			var w := 0.0
			if here <= mid:
				w = 1.0 if i == 0 else clampf(inverse_lerp(log(float(REF[names[i - 1]])), mid, here), 0.0, 1.0)
			else:
				w = 1.0 if i == names.size() - 1 else clampf(inverse_lerp(log(float(REF[names[i + 1]])), mid, here), 0.0, 1.0)
			_mix(names[i], sin(w * PI / 2.0) * (open if i > 0 else 0.8), fire / float(REF[names[i]]) * cp, db)
		_mix("engine_off", (1.0 - revs.load_) * 0.75 * clampf(revs.rpm * 4.0, 0.0, 1.0), fire / REF_OFF * cp, db)
		db += 4.0 * revs.steady        # only the engine steps back, not the rest
		_mix("turbine", (0.25 + 0.6 * revs.load_) * clampf(revs.rpm * 1.2, 0.0, 1.0) if k.type == "hydro" else 0.0, 0.55 + 0.75 * revs.rpm, db - 9.0)
		# the water: quick to bite, a little slower to let go
		var speed: float = clampf(absf(k.f) / k.top, 0.0, 1.3)
		var under: Array = a.water(k)
		var names2 := ["hull", "slap", "spray", "rapids"]
		for i in 4:
			var was: float = gains[names2[i]]
			var want: float = under[i]
			_mix(names2[i], lerpf(was, want, 1.0 - exp(-(22.0 if want > was else 9.0) * dt)), [0.72 + 0.4 * speed, 0.75 + 0.45 * speed, 0.85 + 0.25 * speed, 1.0][i], db + float([-2.0, 0.0, 1.0, 1.0][i]))
		_mix("wind", minf(speed * speed * 0.5 + (0.3 if k.air else 0.0), 1.0), 0.7 + 0.45 * speed, db)
		_mix("crowd", lerpf(gains["crowd"], a.crowd_near(k), 1.0 - exp(-2.5 * dt)), 1.0, db - 3.0 + 15.0 * quiet)

class Rival:
	var a
	var id := 0
	var away := 999.0
	var revs := Revs.new()
	var motor: AudioStreamPlayer3D
	var wash: AudioStreamPlayer3D
	var gain := 0.0
	var sq := 0.0

	func setup(audio, boat_id: int, view: Node3D) -> void:
		a = audio
		id = boat_id
		motor = _player("engine_mid", view)
		wash = _player("hull", view)

	func _player(n: String, view: Node3D) -> AudioStreamPlayer3D:
		var pl := AudioStreamPlayer3D.new()
		pl.bus = a.bus()
		pl.stream = a._streams[n]
		pl.unit_size = 7.0
		pl.max_distance = NEAR_FAR
		pl.attenuation_filter_cutoff_hz = 20500.0   # no low-pass per player: it costs on a phone
		pl.panning_strength = 0.8
		view.add_child(pl)
		return pl

	func silence() -> void:
		gain = 0.0
		sq = 0.0
		for pl in [motor, wash]:
			if is_instance_valid(pl) and pl.playing:
				pl.stop()

	func frame(dt: float, extra: float, me, near: bool) -> void:
		if not is_instance_valid(motor):
			return
		var k = a.game.engine.boat(id)
		revs.step(k, a.game.engine, dt, true)
		var hear: bool = near and away < NEAR_FAR and not k.gone
		gain = move_toward(gain, 1.0 if hear else 0.0, dt * 3.0)
		if gain <= 0.001:
			silence()
			return
		# coming closer = higher, going away = lower (stronger than in life, so it reads at racing speed)
		var to: Vector2 = k.pos - me.pos
		var closing: float = -(k.vel - me.vel).dot(to.normalized()) if to.length() > 0.5 else 0.0
		var bend := clampf(1.0 + closing / 160.0, 0.82, 1.22)
		motor.volume_db = linear_to_db(gain * (0.45 + 0.55 * revs.load_)) + RIVAL_DB + extra
		motor.pitch_scale = clampf(revs.fire() / float(REF["engine_mid"]) * a.pitch_of(id) * bend * (0.94 + 0.03 * id), 0.25, 4.0)
		if not motor.playing:
			motor.play(randf())
		sq = lerpf(sq, float(a.water(k)[0]) * gain, 1.0 - exp(-14.0 * dt))
		if sq > 0.02:
			wash.volume_db = linear_to_db(sq) + RIVAL_DB - 5.0 + extra
			wash.pitch_scale = (0.9 + 0.04 * id) * bend
			if not wash.playing:
				wash.play(randf())
		elif wash.playing:
			wash.stop()

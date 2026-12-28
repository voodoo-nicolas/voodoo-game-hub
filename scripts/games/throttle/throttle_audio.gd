extends Node

## Throttle: what the bikes sound like. The sounds are made by tools/throttle_sounds.py (games/throttle/sfx/); this
## node mixes them from the bikes' state every frame, so nothing in the race engine knows about sound.
## - A Voice per person on this device: five engine loops crossfaded by revs (idle / low / mid / high, and "off" for a
##   closed throttle), dirt, mud and water under the tyres, wind. In the air the engine screams and the ground is silent.
## - The other bikes: one engine loop and one dirt loop each, placed in the 3D world. Only the NEAR_MAX closest play.
## Everything runs on the SFX bus at the player's "game" volume, and stops with the race.

const DIR := "res://games/throttle/sfx/"
## Firing frequency (Hz) each loop was made at: tools/throttle_sounds.py LOOPS.
const REF := {"engine_idle": 16.0, "engine_low": 31.0, "engine_mid": 54.0, "engine_high": 86.0}
const REF_OFF := 46.0
const FIRE_IDLE := 16.0
const FIRE_TOP := 90.0
const LOOPS := ["engine_idle", "engine_low", "engine_mid", "engine_high", "engine_off", "dirt", "mud", "water", "wind", "skid", "rattle", "crowd"]
const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")
const SoundLib = preload("res://scripts/games/throttle/sound_lib.gd")
const NEAR_MAX := 3
const NEAR_FAR := 55.0     # metres: further than this a rival is not heard
const OWN_DB := -9.0
const RIVAL_DB := -7.0
## Old thumpers growl, small things scream.
const BIKE_PITCH := {"ranger": 0.9, "retro": 0.78, "volt": 1.7, "jet": 1.35, "dino": 0.7, "bones": 0.84}

var game
var voices: Array = []       # Voice, one per person on this device
var rivals: Array = []       # Rival, one per other bike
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
	rivals.clear()    # their players were children of the old race's bikes
	for id in mine:
		var v := Voice.new()
		v.setup(self, int(id), 0.0 if mine.size() == 1 else -3.0)
		voices.append(v)
	for k in game.engine.bikes:
		if not (k.id in mine):
			var r := Rival.new()
			r.setup(self, k.id, game.world.bikes[k.id])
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
	var me = game.engine.bike(voices[0].id) if not voices.is_empty() else null
	if me == null:
		return
	var order: Array = []
	for r in rivals:
		r.away = me.pos.distance_to(game.engine.bike(r.id).pos)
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
	return float(BIKE_PITCH.get(str(game.world.look_of(id).bike), 1.0))

## How much of the crowd this bike hears, 0..1: they stand at the start and the finish; an arena is full of them.
func crowd_near(k) -> float:
	var tr: Dictionary = game.engine.track
	var n := float(tr.n)
	var d: float = minf(fposmod(k.s, n), n - fposmod(k.s, n))
	if bool(tr.get("way", false)):
		d = minf(absf(k.s), absf(k.s - float(tr.get("fin", 0))))
	var near := clampf(1.0 - d / 110.0, 0.0, 1.0)
	return maxf(near, 0.42) if str(tr.get("theme", "")) == "arena" else near

## How loud each kind of ground is under these wheels: [dirt, mud, water], 0..1.
func ground(k) -> Array:
	if k.air or k.gone or k.crash_t > 0.0:
		return [0.0, 0.0, 0.0]
	var speed: float = clampf(absf(k.f) / maxf(k.top, 1.0), 0.0, 1.2)
	var roll := clampf(speed * 1.6, 0.0, 1.0)
	if k.surf == Tracks.WATER:
		return [0.0, 0.0, roll]
	if k.surf == Tracks.MUD:
		return [0.15 * roll, roll, 0.0]
	var loose: float = {Tracks.DIRT: 0.3, Tracks.GRAVEL: 0.75, Tracks.SAND: 0.6, Tracks.GRASS: 0.35, Tracks.SNOW: 0.4, Tracks.ICE: 0.08, Tracks.ROCK: 0.5, Tracks.ASH: 0.5}.get(k.surf, 0.3)
	if k.rough:
		loose = maxf(loose, 0.6)
	var spin := 0.6 if game.engine.t >= 0.0 and game.engine.t < 0.9 and k.in_gas else 0.0      # tearing off the line
	return [clampf(maxf(loose * roll + 0.65 * k.slide * roll, spin), 0.0, 1.0), 0.0, 0.0]

## The revs of one engine, 0 (idle) to about 1.25 (boosting in top gear), and how open its throttle is.
class Revs:
	var rpm := 0.0
	var load_ := 0.0
	var gear := 0
	var cut := 0.0          # seconds of closed throttle left in a gear change
	var phase := randf()
	var shifted := false    # changed up in this frame
	var lifted := false     # let go of the throttle at high revs in this frame
	var steady := 0.0       # 0..1: how long the note has stood still (the ear tires of it: it steps back)
	var _was_gas := false

	func step(k, e, dt: float, blips: bool) -> void:
		shifted = false
		lifted = false
		cut = maxf(0.0, cut - dt)
		var want := 0.0
		var gas: bool = k.in_gas or k.boosting
		var rate := 14.0
		var ms := Time.get_ticks_msec() * 0.001
		if e.t < 0.0:
			# on the grid: the throttle revs it up freely; riders without a hand on it blip it
			gear = 0
			var beat := fposmod(-e.t * 1.05 + phase * 0.5, 1.0)
			gas = k.in_gas or (blips and e.t > -3.1 and beat < 0.36)
			var by_hand: bool = k.human and (k.rev > 0.13 or not blips)
			want = 0.86 + 0.07 * signf(sin(ms * 75.0)) if gas else 0.02
			rate = 6.5 if gas else 4.0
			if by_hand:      # what you hear is what the rev counter shows
				want = maxf(0.0, (k.rev - 0.12) / 0.88 * 1.05) + (0.06 * signf(sin(ms * 75.0)) if k.rev > 0.97 else 0.0)
				rate = 14.0
		else:
			var g_: int = e.gear_of(k)
			if g_ > gear and gear > 0:
				cut = 0.09
				shifted = true
			gear = g_
			want = clampf(e.revs_of(k), 0.05, 1.15)
			if k.air:
				want = 1.02 + 0.03 * signf(sin(ms * 70.0)) if gas else 0.4      # nothing to push against
			elif not gas:
				want *= 0.86
			want -= 0.05 * absf(k.in_steer) + 0.25 * clampf(k.grade, -0.2, 0.2)
			want += 0.018 * sin(ms * 2.3 + phase * 6.0) + 0.012 * sin(ms * 5.1 + phase * 11.0)
			if k.boosting:
				want = minf(want + 0.12, 1.2)
			if k.stall_t > 0.0:      # it coughs
				want = 0.1 + 0.22 * maxf(0.0, sin(ms * 21.0))
			if k.crash_t > 0.0:
				want = 0.05
				gas = false
			if k.surf in [Tracks.MUD, Tracks.WATER, Tracks.SAND] and not k.air:      # the wheel digs in
				want += 0.07 * sin(ms * 20.0 + phase * 9.0)
		steady = move_toward(steady, 1.0 if absf(want - rpm) < 0.05 and e.t > 0.0 else 0.0, dt * (0.4 if absf(want - rpm) < 0.05 else 3.0))
		rpm = lerpf(rpm, want, 1.0 - exp(-rate * dt))
		lifted = _was_gas and not gas and rpm > 0.68 and k.crash_t <= 0.0
		_was_gas = gas
		load_ = move_toward(load_, 1.0 if (gas and cut <= 0.0) else 0.0, dt * (9.0 if gas else 6.0))

	func fire() -> float:
		return lerpf(FIRE_IDLE, FIRE_TOP, rpm)

class Voice:
	var a
	var id := 0
	var trim := 0.0
	var revs := Revs.new()
	var p := {}              # loop name -> AudioStreamPlayer
	var gains := {}
	var quiet := 0.0         # 1 once the race is over for this bike

	func setup(audio, bike_id: int, trim_db: float) -> void:
		a = audio
		id = bike_id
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
		var k = e.bike(id)
		revs.step(k, e, dt, bool(a.game.prefs.auto_gas))
		if revs.lifted or (revs.shifted and k.boosting):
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
		# the ground: quick to bite, a little slower to let go
		var speed: float = clampf(absf(k.f) / k.top, 0.0, 1.3)
		var under: Array = a.ground(k)
		var names2 := ["dirt", "mud", "water"]
		for i in 3:
			var was: float = gains[names2[i]]
			var want: float = under[i]
			_mix(names2[i], lerpf(was, want, 1.0 - exp(-(24.0 if want > was else 12.0) * dt)), 0.72 + 0.45 * speed + 0.12 * k.slide, db + float([0.0, 2.0, 2.0][i]))
		_mix("wind", minf(speed * speed * 0.5 + (0.3 if k.air else 0.0), 1.0), 0.7 + 0.45 * speed, db)
		# a sliding or locked back wheel, rocks under both, and the people at the fence
		var down: bool = not k.air and k.crash_t <= 0.0 and not k.gone
		var slides: bool = down and k.surf != Tracks.WATER and absf(k.f) > 4.0 and (k.slide > 0.3 or (k.in_brake and k.f > 10.0))
		_mix("skid", lerpf(gains["skid"], (0.55 + 0.45 * clampf(k.slide, 0.0, 1.0)) if slides else 0.0, 1.0 - exp(-(20.0 if slides else 9.0) * dt)), 0.8 + 0.35 * speed, db - 2.0)
		_mix("rattle", lerpf(gains["rattle"], clampf(k.rattle, 0.0, 1.0) * clampf(speed * 1.5, 0.0, 1.0) if down else 0.0, 1.0 - exp(-10.0 * dt)), 0.85 + 0.3 * speed, db - 1.0)
		_mix("crowd", lerpf(gains["crowd"], a.crowd_near(k), 1.0 - exp(-2.5 * dt)), 1.0, db - 3.0 + 15.0 * quiet)

class Rival:
	var a
	var id := 0
	var away := 999.0
	var revs := Revs.new()
	var motor: AudioStreamPlayer3D
	var tyres: AudioStreamPlayer3D
	var gain := 0.0
	var sq := 0.0

	func setup(audio, bike_id: int, view: Node3D) -> void:
		a = audio
		id = bike_id
		motor = _player("engine_mid", view)
		tyres = _player("dirt", view)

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
		for pl in [motor, tyres]:
			if is_instance_valid(pl) and pl.playing:
				pl.stop()

	func frame(dt: float, extra: float, me, near: bool) -> void:
		if not is_instance_valid(motor):
			return
		var k = a.game.engine.bike(id)
		revs.step(k, a.game.engine, dt, true)
		var hear: bool = near and away < NEAR_FAR and not k.gone
		gain = move_toward(gain, 1.0 if hear else 0.0, dt * 3.0)
		if gain <= 0.001:
			silence()
			return
		# coming closer = higher, going away = lower (stronger than in life, so it reads at bike speed)
		var to: Vector2 = k.pos - me.pos
		var closing: float = -(k.vel - me.vel).dot(to.normalized()) if to.length() > 0.5 else 0.0
		var bend := clampf(1.0 + closing / 160.0, 0.82, 1.22)
		motor.volume_db = linear_to_db(gain * (0.45 + 0.55 * revs.load_)) + RIVAL_DB + extra
		motor.pitch_scale = clampf(revs.fire() / float(REF["engine_mid"]) * a.pitch_of(id) * bend * (0.94 + 0.03 * id), 0.25, 4.0)
		if not motor.playing:
			motor.play(randf())
		sq = lerpf(sq, float(a.ground(k)[0]) * gain, 1.0 - exp(-14.0 * dt))
		if sq > 0.02:
			tyres.volume_db = linear_to_db(sq) + RIVAL_DB - 5.0 + extra
			tyres.pitch_scale = (0.9 + 0.04 * id) * bend
			if not tyres.playing:
				tyres.play(randf())
		elif tyres.playing:
			tyres.stop()

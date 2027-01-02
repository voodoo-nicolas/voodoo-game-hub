extends Node

## Mini Racers: what the cars sound like: small buzzing engines (from Road Rage's mixer, 2026-12-31). The sounds are made by tools/mini_racers_sounds.py (games/mini_racers/sfx/); this node
## mixes them from the karts' state every frame, so nothing in the race engine knows about sound.
## - A Voice per person on this device: five engine loops crossfaded by revs (idle / low / mid / high,
##   and "off" for a lifted throttle), tyre squeal, gravel, wind. The revs climb through GEARS.
## - The other karts: one engine loop and one squeal each, placed in the 3D world (they pass on the
##   left or the right, higher as they come, lower as they go). Only the NEAR_MAX closest play.
## Everything runs on the SFX bus at the player's "game" volume, and stops with the race.

const DIR := "res://games/mini_racers/sfx/"
## Firing frequency (Hz) each loop was made at: tools/mini_racers_sounds.py LOOPS.
const REF := {"engine_idle": 46.0, "engine_low": 92.0, "engine_mid": 160.0, "engine_high": 270.0}
const REF_OFF := 140.0
const FIRE_IDLE := 46.0
const FIRE_TOP := 282.0
## Where each gear starts and ends, as a share of top speed.
const GEARS := [0.0, 0.17, 0.34, 0.52, 0.72, 1.05]
const NEAR_MAX := 3
const NEAR_FAR := 55.0     # metres: further than this a rival is not heard
const OWN_DB := -9.0
const RIVAL_DB := -7.0
## Big things growl, small things scream.
const CAR_PITCH := {"stripe": 0.9, "bubble": 1.2, "buggy": 1.08, "scout": 0.85, "cruiser": 0.78, "slipper": 1.32}

var game
var voices: Array = []       # Voice, one per person on this device
var rivals: Array = []       # Rival, one per other kart
var on := false
var _streams := {}
var hush := 0.0          # 0 = racing, 1 = silent: before GO, once everyone here has finished, under the result card
var quiet := false       # no engines, pops or boosts just now (owner, 2026-12-28: nothing before or after the race)
var _pop_t := 0.0
var _wall_t := 0.0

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
	for n in ["engine_idle", "engine_low", "engine_mid", "engine_high", "engine_off", "tyre_squeal", "gravel", "wind", "hoover"]:
		_streams[n] = _load(n, true)
	for n in ["nitro", "backfire_1", "meow", "woof", "screech", "boing", "splat", "squash", "whoosh", "growl", "chomp", "paws", "hiss", "splash", "slip", "tumble", "chuff", "roar"]:
		_streams[n] = _load(n, false)

func bus() -> String:
	return "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"

## A new race: a voice for everyone who drives on this device, a place in the world for the rest.
func start(mine: Array) -> void:
	stop()
	hush = 1.0      # the grid is silent: only the countdown is heard
	quiet = true
	for v in voices:
		v.free_players()
	voices.clear()
	rivals.clear()    # their players were children of the old race's karts
	for id in mine:
		var v := Voice.new()
		v.setup(self, int(id), 0.0 if mine.size() == 1 else -3.0)
		voices.append(v)
	for k in game.engine.karts:
		if not (k.id in mine):
			var r := Rival.new()
			r.setup(self, k.id, game.world.karts[k.id])
			rivals.append(r)
	on = true

func stop() -> void:
	on = false
	_beat.clear()
	if _hoover != null:
		_hoover.stop()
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
	# Engines are heard from GO until the last driver on this device is over the line, and no longer.
	quiet = ending or not racing()
	hush = move_toward(hush, 1.0 if quiet else 0.0, dt * (0.7 if quiet else 4.0))
	if hush >= 1.0:
		if _hoover != null:
			_hoover.stop()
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
	_paws()
	_animals(dt, float(extra))
	extra = float(extra) - 30.0 * hush
	for v in voices:
		v.frame(dt, float(extra))
	# the closest rivals only
	var me = game.engine.kart(voices[0].id) if not voices.is_empty() else null
	if me == null:
		return
	var order: Array = []
	for r in rivals:
		r.away = me.pos.distance_to(game.engine.kart(r.id).pos)
		order.append(r)
	order.sort_custom(func(a, b): return a.away < b.away)
	for i in order.size():
		order[i].frame(dt, float(extra), me, i < NEAR_MAX)

## The cat gallops behind the field: each time its front paws come down, a thump, louder the nearer it is to you; and now
## and then, close to your bumper, it growls.
var _stride := 0
var _growl_t := 0.0
func _paws() -> void:
	var h = game.engine.hunter
	if not h.on or str(h.mode) != "run" or voices.is_empty():
		return
	var n := int(floor(float(h.s) * float(game.engine.track.step) / game.engine.CAT_STRIDE + 0.35))
	if n == _stride:
		return
	_stride = n
	var me = game.engine.kart(voices[0].id)
	var away: float = (me.prog + me.along - float(h.s)) * float(game.engine.track.step)
	if me.out or away < -20.0 or away > 75.0:
		return
	shot("paws", lerpf(2.0, -20.0, clampf(away / 75.0, 0.0, 1.0)), randf_range(0.92, 1.08))
	if away < 26.0:
		game.world.shake = maxf(game.world.shake, 0.32 * (1.0 - clampf(away / 26.0, 0.0, 1.0)))
		if Time.get_ticks_msec() * 0.001 > _growl_t:
			_growl_t = Time.get_ticks_msec() * 0.001 + randf_range(3.5, 6.0)
			shot("roar" if away < 15.0 else "growl", -2.0, randf_range(0.95, 1.1))

## What lives here is heard before it is seen: the dog barks and its paws thud, the train puffs, the vacuum hums.
var _beat := {}         # beast id -> its last step, or seconds until it is heard again
var _hoover: AudioStreamPlayer
func _animals(dt: float, extra: float) -> void:
	var me = game.engine.kart(voices[0].id)
	var hum := 0.0
	for b in game.engine.beasts:
		var kind := str(b.kind)
		if not (kind in ["dog", "train", "vacuum"]):
			continue
		var near: float = clampf(1.0 - me.pos.distance_to(b.pos) / 130.0, 0.0, 1.0)
		if kind == "vacuum":
			hum = maxf(hum, near)
			continue
		if near <= 0.0 or (b.has("go") and float(b.go) < 0.0):
			continue
		var id := int(b.id)
		if kind == "train":
			_beat[id] = float(_beat.get(id, 0.0)) - dt
			if float(_beat[id]) <= 0.0:
				_beat[id] = 0.26
				shot("chuff", lerpf(-22.0, -4.0, near), randf_range(0.94, 1.06))
			continue
		var was: Array = _beat.get(id, [b.pos, 0.0, 0.0])      # where it was, how far since its last step, until it barks
		was[1] = float(was[1]) + (b.pos as Vector2).distance_to(was[0])
		was[0] = b.pos
		was[2] = float(was[2]) - dt
		if float(was[1]) > 13.0:
			was[1] = 0.0
			shot("paws", lerpf(-18.0, 2.0, near), randf_range(0.8, 0.95))
		if float(was[2]) <= 0.0:
			was[2] = randf_range(2.2, 4.0)
			shot("woof", lerpf(-14.0, 2.0, near), randf_range(0.92, 1.1))
		_beat[id] = was
	if _hoover == null:
		_hoover = AudioStreamPlayer.new()
		_hoover.bus = bus()
		_hoover.stream = _streams.hoover
		add_child(_hoover)
	if hum <= 0.02 or _hoover.stream == null:
		_hoover.stop()
		return
	_hoover.volume_db = lerpf(-36.0, -9.0, hum) + extra - 30.0 * hush
	if not _hoover.playing:
		_hoover.play()

## From GO until the last driver on this device is over the line.
func racing() -> bool:
	if game.engine.t < 0.0:
		return false
	for v in voices:
		if not game.engine.kart(v.id).finished:
			return true
	return false

func shot(name: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if not racing() or bool(game.get("_mute")):
		return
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
	shot("backfire_1", db, randf_range(0.9, 1.2))

## Rubbing along a barrier reports a knock every step: one sound a quarter of a second is enough.
func may_knock() -> bool:
	if _wall_t > 0.0:
		return false
	_wall_t = 0.25
	return true

func pitch_of(id: int) -> float:
	return float(CAR_PITCH.get(str(game.world.look_of(id).car), 1.0))

## How hard the tyres are sliding, 0..1 (own karts and rivals alike).
func slide(k) -> float:
	if k.hop_t > 0.0 or k.air > 0.0 or k.fall_t > 0.0 or k.flip_t > 0.0 or k.offroad or k.mud or k.gone:
		return 0.0
	var fast := clampf(absf(k.f) / 12.0, 0.0, 1.0)
	if k.spin_t > 0.0:
		return fast * 0.95 + (0.6 if game.engine.t < 1.2 else 0.0) * (1.0 - fast)
	if k.drift != 0:
		return 0.7 + 0.2 * clampf(float(k.in_steer) * k.drift, 0.0, 1.0)
	if k.in_brake and k.f > 10.0:
		return 0.75
	if game.engine.t >= 0.0 and game.engine.t < 0.7 and k.in_gas:
		return 0.6                                    # pulling away from the line
	return 0.28 * clampf((absf(k.in_steer) - 0.8) * 5.0, 0.0, 1.0) * clampf((k.f / k.top - 0.8) * 5.0, 0.0, 1.0)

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
	var closed := 0.0       # 0..1: the throttle has really been shut for a moment (a gear change does not count)
	var _since := 9.0       # seconds since the last gear change

	func step(k, e, dt: float, blips: bool) -> void:
		shifted = false
		lifted = false
		cut = maxf(0.0, cut - dt)
		var want := 0.0
		var gas: bool = k.in_gas or k.boost_t > 0.0
		var rate := 9.0
		if e.t < 0.0:
			# on the grid: the throttle revs it up freely; drivers without a hand on it blip it
			gear = 0
			var beat := fposmod(-e.t * 1.05 + phase * 0.5, 1.0)
			gas = k.in_gas or (blips and e.t > -3.1 and beat < 0.36)
			var by_hand: bool = k.human and (k.rev > 0.13 or not blips)
			want = 0.86 + 0.07 * signf(sin(Time.get_ticks_msec() * 0.075)) if gas else 0.02   # stutters at the limiter
			rate = 6.5 if gas else 4.0
			if by_hand:      # what you hear is what the rev counter shows
				want = maxf(0.0, (k.rev - 0.12) / 0.88 * 1.05) + (0.06 * signf(sin(Time.get_ticks_msec() * 0.075)) if k.rev > 0.97 else 0.0)
				rate = 14.0
		else:
			var ratio: float = absf(k.f) / maxf(k.top, 1.0)
			# A speed that sits on a gear's edge used to change up and down over and over: each change cut the
			# throttle, and that fluttered. Now a change waits a second after the last one (a third of one when the speed has run well past) and down needs a real drop.
			_since += dt
			if gear < GEARS.size() - 2 and ((_since > 1.0 and ratio > float(GEARS[gear + 1]) + 0.015) or (_since > 0.35 and ratio > float(GEARS[gear + 1]) + 0.08)):
				gear += 1
				cut = 0.06
				shifted = true
				_since = 0.0
			if (_since > 1.0 or ratio < float(GEARS[gear]) - 0.2) and gear > 0 and ratio < float(GEARS[gear]) - 0.1:
				gear -= 1
				_since = 0.0
			var lo: float = GEARS[gear]
			var u := (ratio - lo) / (float(GEARS[gear + 1]) - lo)
			want = clampf(lerpf(0.12 if gear == 0 else 0.44, 0.96, u), 0.0, 1.25)
			# flat out it would hum one note for a whole straight: bends load it, hills too, and it hunts a little
			var n: int = e.track.n
			var climb: float = (e.track.pos[(k.idx + 2) % n].y - e.track.pos[k.idx].y) / (2.0 * float(e.Tracks.STEP))
			var ms := Time.get_ticks_msec() * 0.001
			want -= 0.07 * absf(k.in_steer) + 0.5 * clampf(climb, -0.12, 0.12)
			want += 0.018 * sin(ms * 2.3 + phase * 6.0) + 0.012 * sin(ms * 5.1 + phase * 11.0)
			if k.boost_t > 0.0:
				want = minf(want + 0.12, 1.25)
			if k.stall_t > 0.0:      # it coughs
				want = 0.1 + 0.22 * maxf(0.0, sin(ms * 21.0))
			if k.flip_t > 0.0 or k.fall_t > 0.0 or k.spin_t > 0.0 or k.air > 0.0:   # wheels off the ground: it screams
				want = 1.05
				gas = true
			if k.mud or k.offroad:
				want += 0.03 * sin(Time.get_ticks_msec() * 0.006 + phase * 9.0)
			rate = 14.0
		steady = move_toward(steady, 1.0 if absf(want - rpm) < 0.05 and e.t > 0.0 else 0.0, dt * (0.4 if absf(want - rpm) < 0.05 else 3.0))
		rpm = lerpf(rpm, want, 1.0 - exp(-rate * dt))
		lifted = _was_gas and not gas and rpm > 0.68
		_was_gas = gas
		closed = move_toward(closed, 0.0 if gas else 1.0, dt * (8.0 if gas else 2.5))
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
	var quiet := 0.0         # 1 once the race is over for this kart

	func setup(audio, kart_id: int, trim_db: float) -> void:
		a = audio
		id = kart_id
		trim = trim_db
		for n in ["engine_idle", "engine_low", "engine_mid", "engine_high", "engine_off", "tyre_squeal", "gravel", "wind"]:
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
		var k = e.kart(id)
		revs.step(k, e, dt, bool(a.game.prefs.auto_gas))
		# (owner, 2026-12-28: "a fluttering, sputtering sound often": no pop on every lift or boosted gear change;
		# pops are left to the boosts and the hits)
		quiet = move_toward(quiet, 1.0 if k.finished else 0.0, dt * 0.5)
		var db: float = OWN_DB + trim + extra - 40.0 * quiet - 4.0 * revs.steady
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
		_mix("engine_off", revs.closed * 0.45 * clampf(revs.rpm * 4.0, 0.0, 1.0), fire / REF_OFF * cp, db)
		# tyres: quick to bite, a little slower to let go
		var want: float = a.slide(k)
		db += 4.0 * revs.steady        # only the engine steps back, not the rest
		var sq := lerpf(float(gains["tyre_squeal"]), want, 1.0 - exp(-(22.0 if want > float(gains["tyre_squeal"]) else 11.0) * dt))
		_mix("tyre_squeal", sq, 0.82 + 0.3 * clampf(absf(k.f) / k.top, 0.0, 1.2) + 0.05 * absf(k.in_steer), db - 3.0)
		# off the road, in the mud, or two wheels on the kerb
		var speed: float = clampf(absf(k.f) / k.top, 0.0, 1.3)
		var rough := 0.0
		var pitch := 0.75 + 0.5 * speed
		if k.fall_t <= 0.0 and k.flip_t <= 0.0 and k.hop_t <= 0.0 and k.air <= 0.0:
			if k.offroad or k.mud:
				rough = clampf(speed * 2.2, 0.0, 1.0)
			else:
				var on: String = e.Tracks.surf_at(e.track, k.idx)
				rough = clampf(speed, 0.0, 1.0) * float({"dirt": 0.75, "rock": 0.95, "grass": 0.45, "stone": 0.22}.get(on, 0.0))
				pitch *= {"rock": 0.8, "stone": 1.4}.get(on, 1.15)
		_mix("gravel", lerpf(float(gains["gravel"]), rough, 1.0 - exp(-14.0 * dt)), pitch, db + 1.0)
		_mix("wind", speed * speed * 0.55, 0.7 + 0.45 * speed, db)

class Rival:
	var a
	var id := 0
	var away := 999.0
	var revs := Revs.new()
	var motor: AudioStreamPlayer3D
	var tyres: AudioStreamPlayer3D
	var gain := 0.0
	var sq := 0.0

	func setup(audio, kart_id: int, view: Node3D) -> void:
		a = audio
		id = kart_id
		motor = _player("engine_mid", view)
		tyres = _player("tyre_squeal", view)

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
		var k = a.game.engine.kart(id)
		revs.step(k, a.game.engine, dt, true)
		var hear: bool = near and away < NEAR_FAR and not k.gone
		gain = move_toward(gain, 1.0 if hear else 0.0, dt * 3.0)
		if gain <= 0.001:
			silence()
			return
		# coming closer = higher, going away = lower (stronger than in life, so it reads at kart speed)
		var to: Vector2 = k.pos - me.pos
		var closing: float = -(k.vel - me.vel).dot(to.normalized()) if to.length() > 0.5 else 0.0
		var bend := clampf(1.0 + closing / 160.0, 0.82, 1.22)
		motor.volume_db = linear_to_db(gain * (0.45 + 0.55 * revs.load_)) + RIVAL_DB + extra
		motor.pitch_scale = clampf(revs.fire() / float(REF["engine_mid"]) * a.pitch_of(id) * bend * (0.94 + 0.03 * id), 0.25, 4.0)
		if not motor.playing:
			motor.play(randf())
		sq = lerpf(sq, a.slide(k) * gain, 1.0 - exp(-14.0 * dt))
		if sq > 0.02:
			tyres.volume_db = linear_to_db(sq) + RIVAL_DB - 5.0 + extra
			tyres.pitch_scale = (0.9 + 0.04 * id) * bend
			if not tyres.playing:
				tyres.play(randf())
		elif tyres.playing:
			tyres.stop()

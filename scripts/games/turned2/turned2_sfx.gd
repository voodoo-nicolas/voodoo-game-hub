extends RefCounted

## Placeholder sounds for Turned, synthesized in code (final audio comes later, from the audio plan).
## Played through the hub's Sfx autoload when it is there (so the app's sound settings apply),
## else on a small player of our own. Names: heartbeat, pulse, breath, pickup, unlock, burn,
## step, door, whoosh, death, knock.

const RATE := 22050
## [Dec-2026 audit] Plain effects play recorded takes from the shared sound library (media/common/sfx,
## via sound_lib.gd); the story sounds (heartbeat, pulse, breath, burn, death, whoosh, tick) stay
## synthesized until the game's own audio plan. The synth is also the fallback if a take is missing.
const SoundLib = preload("res://scripts/games/turned2/sound_lib.gd")
const RECORDED := {
	"door": "rpg/door_open", "door_close": "rpg/door_close", "step": "impact/footstep_wood", "step_stone": "impact/footstep_concrete",
	"step_carpet": "impact/footstep_carpet", "step_grass": "impact/footstep_grass", "pickup": "rpg/handle_small_leather",
	"unlock": "rpg/metal_latch", "locked": "rpg/metal_latch", "bark": "creature/barking", "cloth": "rpg/cloth", "page": "rpg/book_flip",
	"creak": "rpg/creak", "break": "impact/glass_light", "chatter": "ambient/crowd_chatter",
}
## The sounds of the places, made by tools/turned2_audio.py (our own).
const OWN_DIR := "res://games/turned2/audio/"
const OWN := ["wind", "leaves", "fire", "rain", "water", "clock", "owl", "bell_far", "horse", "thunder", "piano",
	"organ_waves", "organ_lullaby", "organ_broken", "coo", "wings", "meow", "hiss", "purr", "laugh", "applause", "cuckoo", "shutter"]

static var _streams := {}

static func stream(name: String) -> AudioStreamWAV:
	if _streams.has(name):
		return _streams[name]
	var s := _wav(_samples(name))
	_streams[name] = s
	return s

## Plays `name` from `host` (any node in the tree). `db` trims the volume.
static func play(host: Node, name: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if host == null or not host.is_inside_tree():
		return
	var s := _find(name)
	var sfx := host.get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("play_stream"):
		sfx.play_stream(s, db, pitch, "game")
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	host.add_child(p)
	p.play()

static func _find(name: String) -> AudioStream:
	var s: AudioStream = SoundLib.stream_for(RECORDED[name]) if RECORDED.has(name) else null
	if s == null and name in OWN and ResourceLoader.exists(OWN_DIR + name + ".ogg"):
		s = load(OWN_DIR + name + ".ogg")
	return s if s != null else stream(name)

## A sound that goes on for as long as `host` lives, faded in; it follows the app's sound settings.
static func loop(host: Node, name: String, db: float = 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	host.add_child(p)
	var settings = host.get_node_or_null("/root/Settings")
	if settings != null and settings.has_method("group_db"):
		var extra = settings.group_db("game")
		if extra == null:
			return p
		db += float(extra)
	var s: AudioStream = _find(name).duplicate()
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = s.data.size() / 2
	p.stream = s
	p.volume_db = -60.0
	p.play(randf() * maxf(0.0, s.get_length() - 0.5))
	host.create_tween().tween_property(p, "volume_db", db, 1.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	return p

static func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w

static func _buf(seconds: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(seconds * RATE))
	return a

static func _samples(name: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	match name:
		"heartbeat":
			var a := _buf(0.95)
			for i in a.size():
				var t := float(i) / RATE
				a[i] = _thump(t, 0.0, 52.0, 0.9) + _thump(t, 0.3, 46.0, 0.6)
			return a
		"pulse":
			var a := _buf(1.4)
			for i in a.size():
				var t := float(i) / RATE
				var env := sin(PI * t / 1.4)
				a[i] = sin(TAU * 58.0 * t) * env * env * 0.7 * (0.75 + 0.25 * sin(TAU * 7.0 * t)) \
					+ sin(TAU * 116.0 * t) * env * 0.12
			return a
		"breath":
			var a := _buf(0.9)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / RATE
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.12
				a[i] = lp * sin(PI * t / 0.9) * 0.55
			return a
		"pickup":
			var a := _buf(0.16)
			for i in a.size():
				var t := float(i) / RATE
				a[i] = sin(TAU * 520.0 * t) * exp(-t * 28.0) * 0.4 + sin(TAU * 780.0 * t) * exp(-t * 34.0) * 0.2
			return a
		"unlock":
			var a := _buf(1.3)
			var notes := [330.0, 392.0, 494.0, 659.0]
			for i in a.size():
				var t := float(i) / RATE
				var v := 0.0
				for k in notes.size():
					var tk := t - float(k) * 0.14
					if tk > 0.0:
						v += sin(TAU * float(notes[k]) * tk) * exp(-tk * 3.2) * 0.2
				a[i] = v
			return a
		"burn":
			var a := _buf(0.4)
			for i in a.size():
				var t := float(i) / RATE
				var click := 1.0 if rng.randf() < 0.012 else 0.0
				a[i] = (rng.randf_range(-1.0, 1.0) * click * 0.7 + rng.randf_range(-0.04, 0.04)) * exp(-t * 4.0)
			return a
		"step":
			var a := _buf(0.07)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / RATE
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
				a[i] = lp * exp(-t * 60.0) * 0.6
			return a
		"door":
			var a := _buf(0.5)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / RATE
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08
				a[i] = sin(TAU * 70.0 * t) * exp(-t * 14.0) * 0.5 + lp * exp(-t * 6.0) * 0.4
			return a
		"whoosh":
			var a := _buf(0.3)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / RATE
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.06
				a[i] = lp * sin(PI * t / 0.3) * 0.5
			return a
		"break":
			# a glass cracking: a tick, a high ring, a few splinters
			var a := _buf(0.35)
			for i in a.size():
				var t := float(i) / RATE
				var splinter := 1.0 if rng.randf() < 0.004 else 0.0
				a[i] = (sin(TAU * 3100.0 * t) * 0.3 * exp(-t * 14.0) + rng.randf_range(-1.0, 1.0) * splinter * 0.5) * exp(-t * 6.0) + rng.randf_range(-1.0, 1.0) * 0.4 * exp(-t * 160.0)
			return a
		"cough":
			# two rough coughs
			var a := _buf(0.5)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / RATE
				var u := fposmod(t, 0.22)
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
				a[i] = lp * exp(-u * 20.0) * (1.0 if t < 0.44 else 0.0) * 0.7
			return a
		"knock":
			# three knocks on an oak door
			var a := _buf(1.7)
			var lp := 0.0
			for i in a.size():
				var t := float(i) / RATE
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.20
				var v := 0.0
				for at in [0.0, 0.52, 1.04]:
					var x := t - float(at)
					if x > 0.0:
						v += sin(TAU * (96.0 + 60.0 * exp(-x * 60.0)) * x) * exp(-x * 24.0) * 0.75 + lp * exp(-x * 90.0) * 0.7 + sin(TAU * 211.0 * x) * exp(-x * 34.0) * 0.18
				a[i] = v
			return a
		"tick":
			# a watch: a dry click with a small ring
			var a := _buf(0.09)
			for i in a.size():
				var t := float(i) / RATE
				a[i] = (sin(TAU * 2300.0 * t) * 0.35 + rng.randf_range(-1.0, 1.0) * 0.25) * exp(-t * 90.0)
			return a
		"bark":
			# a dog far away: two short rough barks
			var a := _buf(0.42)
			var ph := 0.0
			for i in a.size():
				var t := float(i) / RATE
				var u := fposmod(t, 0.2)
				ph += TAU * (380.0 - 700.0 * u) / RATE
				var env := exp(-u * 16.0) * (1.0 if t < 0.34 else 0.0)
				a[i] = (sin(ph) * 0.5 + rng.randf_range(-1.0, 1.0) * 0.25) * env
			return a
		"whistle":
			# a constable's whistle, two notes at once, blown twice
			var a := _buf(1.25)
			var p1 := 0.0
			var p2 := 0.0
			var lp := 0.0
			for i in a.size():
				var t := float(i) / RATE
				var u := t if t < 0.42 else t - 0.52
				var ln := 0.40 if t < 0.42 else 0.70
				var env := clampf(u * 40.0, 0.0, 1.0) * clampf((ln - u) * 18.0, 0.0, 1.0) if u > 0.0 else 0.0
				var wob := 1.0 + 0.012 * sin(TAU * 31.0 * t)
				p1 += TAU * 2080.0 * wob / RATE
				p2 += TAU * 2390.0 * wob / RATE
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.6
				a[i] = (sin(p1) * 0.24 + sin(p2) * 0.20 + lp * 0.07) * env * (0.72 + 0.28 * sin(TAU * 31.0 * t))
			return a
		"squeak":
			var a := _buf(0.34)
			var ph := 0.0
			for i in a.size():
				var t := float(i) / RATE
				var u := fposmod(t, 0.115)
				ph += TAU * (3300.0 + 1500.0 * sin(PI * u / 0.09)) / RATE
				a[i] = sin(ph) * (sin(PI * clampf(u / 0.07, 0.0, 1.0))) * 0.22 * (1.0 if t < 0.30 else 0.0)
			return a
		"growl":
			# low in the throat, with teeth
			var a := _buf(1.1)
			var ph := 0.0
			var lp := 0.0
			for i in a.size():
				var t := float(i) / RATE
				ph += TAU * (62.0 + 9.0 * sin(TAU * 1.6 * t)) / RATE
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.10
				var saw := fposmod(ph / TAU, 1.0) * 2.0 - 1.0
				a[i] = (saw * 0.30 + lp * 0.9) * (0.55 + 0.45 * sin(TAU * 27.0 * t)) * sin(PI * t / 1.1) * 0.62
			return a
		"death":
			var a := _buf(1.2)
			var ph := 0.0
			for i in a.size():
				var t := float(i) / RATE
				ph += TAU * (220.0 * exp(-t * 2.2) + 40.0) / RATE
				a[i] = sin(ph) * exp(-t * 2.0) * 0.5
			return a
	return _buf(0.05)

## One thump of a heartbeat starting at `start` seconds: a falling low sine with a quick decay.
static func _thump(t: float, start: float, hz: float, amp: float) -> float:
	var x := t - start
	if x < 0.0:
		return 0.0
	return sin(TAU * (hz + 30.0 * exp(-x * 30.0)) * x) * exp(-x * 14.0) * amp * 0.7

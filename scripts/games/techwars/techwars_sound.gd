extends RefCounted

## TechWars: its sounds. Guns, steps, jets, beams and warnings are worked out here once and kept (no files); explosions,
## metal and jingles are recordings of the shared library (sound_lib.gd). d = how far away something is, in metres.

const SoundLib = preload("res://scripts/games/techwars/sound_lib.gd")
const RATE := 22050
const ALL := ["autocannon", "scatter", "railgun", "plasma", "missiles", "mortar", "step", "dash", "bolt", "charge", "lance", "alarm", "tick", "crit", "boot", "flame", "beam", "jets", "drop", "melt"]

static var _kept := {}

static func _db(d: float) -> float:
	return -minf(26.0, d * 0.22)

static func put(node: Node, k: String, db: float = 0.0, d: float = 0.0, pitch: float = 0.0) -> void:
	var s = node.get_node_or_null("/root/Sfx")
	if s != null and s.has_method("play_stream"):
		s.play_stream(wave(k), db + _db(d), pitch if pitch > 0.0 else randf_range(0.95, 1.05), "game")

static func gun(node: Node, id: String) -> void:
	if id in ["ripper", "swarm", "doomsday"]:          # deeper or higher cousins of the first ones
		put(node, {"ripper": "autocannon", "swarm": "missiles", "doomsday": "mortar"}[id], {"ripper": -11.0, "swarm": -6.0, "doomsday": -1.0}[id], 0.0, {"ripper": 1.5, "swarm": 1.3, "doomsday": 0.62}[id])
		return
	put(node, id, {"autocannon": -13.0, "scatter": -4.0, "railgun": -3.0, "plasma": -10.0, "missiles": -7.0, "mortar": -4.0}.get(id, -8.0))

static func boom(node: Node, d: float, big: float) -> void:
	SoundLib.play(node, "scifi/low_frequency_explosion" if big > 1.8 else "scifi/explosion_crunch", -5.0 + minf(big, 3.0) * 2.0 + _db(d), "game", randf_range(0.8, 1.0) / (0.8 + big * 0.2))

static func clang(node: Node, d: float, hard: bool) -> void:
	if hard:
		SoundLib.play(node, "impact/metal_heavy", -5.0 + _db(d), "game", randf_range(0.7, 0.85))
	else:
		SoundLib.play(node, "impact/metal_medium", -13.0 + _db(d), "game", randf_range(0.85, 1.1))

static func loop(node: Node, k: String, db: float) -> AudioStreamPlayer:
	if node.get_node_or_null("/root/Sfx") == null:
		return null
	var s = node.get_node_or_null("/root/Settings")
	if s != null and s.has_method("group_db"):
		var more = s.group_db("game")
		if more == null:
			return null
		db += float(more)
	var p := AudioStreamPlayer.new()
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	p.stream = wave(k)
	p.volume_db = db
	node.add_child(p)
	return p

static func wave(k: String) -> AudioStreamWAV:
	if not _kept.has(k):
		_kept[k] = _make(k)
	return _kept[k]

static func _wav(buf: PackedFloat32Array, looped: bool = false) -> AudioStreamWAV:
	if looped:                                       # its end runs into its start
		var fade := int(RATE * 0.12)
		for i in fade:
			buf[i] = lerpf(buf[buf.size() - fade + i], buf[i], float(i) / fade)
		buf.resize(buf.size() - fade)
	var peak := 0.001
	for v in buf:
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(buf[i] / peak * 29000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = buf.size()
	return w

## [seconds, noise that dies fast, how dull it is, deep thump Hz, how fast the thump dies, rumble after it]
const BLASTS := {
	"autocannon": [0.20, 34.0, 0.45, 110.0, 30.0, 0.0],
	"scatter": [0.60, 13.0, 0.30, 70.0, 12.0, 0.5],
	"mortar": [0.75, 16.0, 0.14, 54.0, 8.0, 0.6],
	"step": [0.34, 40.0, 0.10, 46.0, 16.0, 0.10],
	"drop": [1.10, 9.0, 0.10, 38.0, 5.0, 0.8],
}

static func _make(k: String) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = k.hash()
	var buf := PackedFloat32Array()
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	if BLASTS.has(k):
		var b: Array = BLASTS[k]
		buf.resize(int(b[0] * RATE))
		for i in buf.size():
			var t := float(i) / RATE
			var n := r.randf_range(-1.0, 1.0)
			lp += (n - lp) * b[2]
			lp2 += (n - lp2) * 0.03
			ph += TAU * b[3] * (1.0 + 1.4 * exp(-t * 40.0)) / RATE
			buf[i] = lp * exp(-t * b[1]) * 1.5 + sin(ph) * exp(-t * b[4]) * 0.9 + lp2 * b[5] * exp(-t * 4.0) * minf(1.0, t * 20.0) * 2.0
			if k == "step":                          # iron on the ground, and the leg's hydraulics
				buf[i] += 0.16 * sin(TAU * 412.0 * t) * exp(-t * 26.0) + 0.05 * (n - lp) * smoothstep(0.08, 0.14, t) * exp(-(t - 0.1) * 16.0)
		return _wav(buf)
	var secs: float = {"railgun": 0.9, "plasma": 0.32, "missiles": 0.8, "dash": 0.55, "bolt": 0.20, "charge": 1.2, "lance": 0.7, "alarm": 0.30, "tick": 0.05, "crit": 0.12, "boot": 1.5, "flame": 1.1, "beam": 0.9, "jets": 1.1, "melt": 0.9}.get(k, 0.1)
	buf.resize(int(secs * RATE))
	for i in buf.size():
		var t := float(i) / RATE
		var u := t / secs
		var n := r.randf_range(-1.0, 1.0)
		var v := 0.0
		match k:
			"railgun":
				lp += (n - lp) * 0.35
				ph += TAU * (2600.0 * exp(-t * 9.0) + 70.0) / RATE
				v = sin(ph) * exp(-t * 6.0) + lp * exp(-t * 18.0) * 1.2 + sin(ph * 0.5) * 0.5 * exp(-t * 3.5)
			"plasma":
				ph += TAU * (760.0 * exp(-t * 11.0) + 120.0) / RATE
				lp += (n - lp) * 0.2
				v = (sin(ph) + 0.4 * sin(ph * 2.01)) * exp(-t * 11.0) + lp * exp(-t * 16.0) * 0.7
			"missiles":
				lp += (n - lp) * (0.10 + 0.22 * u)
				v = lp * minf(1.0, t * 26.0) * exp(-t * 3.6) * 1.6 + n * exp(-t * 60.0) * 0.6
			"dash":
				lp += (n - lp) * (0.34 - 0.28 * u)
				ph += TAU * (190.0 - 110.0 * u) / RATE
				v = lp * sin(PI * pow(u, 0.4)) * 1.5 + sin(ph) * 0.35 * (1.0 - u)
			"bolt":
				ph += TAU * (980.0 * exp(-t * 16.0) + 160.0) / RATE
				v = signf(sin(ph)) * 0.5 * exp(-t * 17.0) + n * exp(-t * 60.0) * 0.4
			"charge":                                 # a beam is loading: a whine that climbs
				ph += TAU * lerpf(210.0, 940.0, u * u) / RATE
				v = (sin(ph) + 0.35 * sin(ph * 2.0) + 0.2 * sin(ph * 3.01)) * u * (0.75 + 0.25 * sin(TAU * lerpf(9.0, 30.0, u) * t)) * minf(1.0, (1.0 - u) * 20.0)
			"lance":
				lp += (n - lp) * 0.3
				ph += TAU * (1500.0 * exp(-t * 5.0) + 90.0) / RATE
				v = (sin(ph) * 0.8 + signf(sin(ph * 0.5)) * 0.25 + lp * 0.9) * exp(-t * 6.0)
			"alarm":
				ph += TAU * (880.0 if u < 0.5 else 660.0) / RATE
				v = (sin(ph) + 0.3 * sin(ph * 3.0)) * minf(1.0, (1.0 - u) * 12.0) * minf(1.0, u * 40.0)
			"tick":
				v = (n * 0.4 + sin(TAU * 1900.0 * t)) * exp(-t * 90.0)
			"crit":
				v = (sin(TAU * 1560.0 * t) + 0.7 * sin(TAU * 2340.0 * t)) * exp(-t * 34.0)
			"boot":                                   # the suit wakes up: a low hum climbs, three clear tones
				ph += TAU * lerpf(42.0, 118.0, smoothstep(0.0, 0.6, u)) / RATE
				lp += (n - lp) * 0.05
				v = (sin(ph) + 0.4 * sin(ph * 2.0) + 0.2 * sin(ph * 3.0)) * sin(PI * pow(u, 0.6)) * 0.8 + lp * 0.5 * (1.0 - u)
				for q in 3:
					var tt := t - 0.62 - q * 0.17
					if tt > 0.0:
						v += 0.36 * sin(TAU * [523.0, 659.0, 1046.0][q] * tt) * exp(-tt * 13.0)
			"flame":
				lp += (n - lp) * 0.13
				lp2 += (n - lp2) * 0.015
				v = lp * (0.8 + 0.2 * sin(TAU * 13.0 * t)) + lp2 * 2.5
			"beam":
				ph += TAU * 140.0 / RATE
				v = signf(sin(ph)) * 0.3 + sin(ph * 5.0) * 0.35 * (0.7 + 0.3 * sin(TAU * 20.0 * t)) + sin(ph * 8.02) * 0.2 + n * 0.10
			"jets":
				lp += (n - lp) * 0.22
				lp2 += (n - lp2) * 0.02
				v = lp * 0.8 + lp2 * 2.2
			"melt":
				ph += TAU * lerpf(420.0, 60.0, pow(u, 0.5)) / RATE
				lp += (n - lp) * 0.4
				v = sin(ph) * (1.0 - u) + (n - lp) * 0.6 * sin(PI * u)
		buf[i] = v
	return _wav(buf, k in ["flame", "beam", "jets"])

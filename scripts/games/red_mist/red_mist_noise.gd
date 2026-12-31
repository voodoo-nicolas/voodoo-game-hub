extends Node

## Red Mist: the sounds that cover a shot (owner 2026-12-30), made in code (no files). The rules say which one is sounding
## (red_mist_engine.gd cover_now()); this only plays it, fading in and out.

const RATE := 16000
const LOUD := {"plane": -9.0, "train": -10.0, "siren": -16.0, "bell": -10.0, "horn": -13.0, "gen": -14.0}

var _player: AudioStreamPlayer = null
var _kind := ""
var _level := 0.0               # 0..1, the fade
var _want := 0.0
static var _made := {}

## `kind` sounding with `left` seconds to go ("" = quiet).
func play(kind: String, left: float) -> void:
	if not LOUD.has(kind):
		_want = 0.0
		return
	if kind != _kind:
		_start(kind)
	_want = clampf(left / 0.8, 0.0, 1.0)

func hush() -> void:
	_want = 0.0
	_level = 0.0
	if _player:
		_player.stop()
	_kind = ""

func _start(kind: String) -> void:
	_kind = kind
	_level = 0.0
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
		add_child(_player)
	if not _made.has(kind):
		_made[kind] = _make(kind)
	_player.stream = _made[kind]
	_player.volume_db = -60.0
	_player.play()

func _process(delta: float) -> void:
	if _player == null or not _player.playing:
		return
	_level = move_toward(_level, _want, delta * 1.6)
	if _level <= 0.0 and _want <= 0.0:
		_player.stop()
		_kind = ""
		return
	var extra := 0.0
	var settings = get_node_or_null("/root/Settings")
	if settings and settings.has_method("group_db"):
		var g = settings.group_db("game")
		if g == null:                      # game sounds are off
			_player.volume_db = -80.0
			return
		extra = float(g)
	_player.volume_db = float(LOUD.get(_kind, -12.0)) + extra + linear_to_db(maxf(_level, 0.001))

## A few seconds of each, looping.
static func _make(kind: String) -> AudioStreamWAV:
	var secs: float = {"plane": 4.0, "train": 2.0, "siren": 3.0, "bell": 1.6, "horn": 4.0, "gen": 2.0}[kind]
	var n := int(RATE * secs)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := r.randf_range(-1.0, 1.0)
		var v := 0.0
		match kind:
			"plane":         # two propellers a hair apart, beating, over a rush of air
				lp += (noise - lp) * 0.06
				v = sin(TAU * 84.0 * t) * 0.5 + sin(TAU * 87.0 * t) * 0.4 + sin(TAU * 169.0 * t) * 0.25 + lp * 1.4
			"train":         # a rumble with the double knock of the wheels over the joints
				lp += (noise - lp) * 0.035
				var k := fposmod(t, 0.5)
				v = lp * 2.6 + noise * (exp(-k * 45.0) + 0.8 * exp(-maxf(0.0, k - 0.13) * 45.0) * float(k >= 0.13)) * 0.55
			"siren":         # an air-raid siren winding up and down
				var f := 520.0 + 260.0 * sin(TAU * t / secs)
				phase += TAU * f / RATE
				v = sin(phase) * 0.7 + sin(phase * 2.0) * 0.2 + sin(phase * 3.0) * 0.1
			"bell":          # one stroke and its long tail
				for p in [[1.0, 1.0, 3.0], [2.0, 0.55, 4.0], [2.76, 0.4, 5.0], [5.4, 0.2, 8.0]]:
					v += sin(TAU * 260.0 * p[0] * t) * p[1] * exp(-t * p[2])
			"horn":          # a ship's horn: two low notes together
				for f in [98.0, 123.0]:
					for h in range(1, 6):
						v += sin(TAU * f * h * t) / (h * 2.0)
				v *= smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(secs - 0.5, secs, t))
			"gen":           # a sick engine: firing unevenly
				lp += (noise - lp) * 0.2
				var k := fposmod(t, 0.085)
				var miss := 0.35 if int(t / 0.085) % 7 == 3 else 1.0
				v = (sin(TAU * 62.0 * t) * 0.6 + lp) * exp(-k * 40.0) * miss * 2.0 + sin(TAU * 41.0 * t) * 0.25
		buf[i] = v
	var peak := 0.001
	for v in buf:
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(buf[i] / peak * 0.9, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w

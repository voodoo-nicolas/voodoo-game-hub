extends RefCounted

## The Hunt: its sounds. Rifle shots, heartbeat, breath, wind, birds and most animal calls are worked out here once and
## kept (no files); wolves, big cats, barks and grunts are recordings of the shared library (sound_lib.gd).

const SoundLib = preload("res://scripts/games/sniper_hold/sound_lib.gd")
const RATE := 22050

## animal -> [kind, pitch]
const CALL := {
	"elk": ["bugle", 1.0], "red_deer": ["roar", 1.0], "moose": ["moan", 0.8], "moose_eu": ["moan", 0.85], "moose_ru": ["moan", 0.75], "whitetail": ["grunt", 1.3], "sika": ["whistle", 0.8],
	"reindeer": ["grunt", 0.9], "roe_deer": ["bark", 1.1], "muntjac": ["bark", 1.25], "brocket": ["snort", 1.3], "coyote": ["howl", 1.45], "red_wolf": ["howl", 1.15], "wolf": ["howl", 1.0],
	"dingo": ["howl", 1.25], "red_fox": ["bark", 1.7], "black_bear": ["growl", 0.75], "grizzly": ["growl", 0.6], "brown_bear": ["growl", 0.55], "bison": ["low", 0.7], "wisent": ["low", 0.75],
	"cape_buffalo": ["low", 0.85], "water_buffalo": ["low", 0.95], "muskox": ["low", 0.8], "wildebeest": ["low", 1.35], "chamois": ["whistle", 1.0], "guanaco": ["bleat", 1.5], "bharal": ["whistle", 0.9],
	"tahr": ["bleat", 0.9], "snow_sheep": ["bleat", 1.0], "springbok": ["whistle", 0.6], "nilgai": ["snort", 0.8], "kudu": ["bark", 0.6], "zebra": ["bray", 1.2], "camel": ["moan", 1.1], "peccary": ["pig", 1.2],
	"wild_boar": ["pig", 0.9], "boar_ru": ["pig", 0.75], "warthog": ["pig", 1.0], "capybara": ["whistle", 1.2], "viscacha": ["whistle", 1.5], "kangaroo": ["snort", 1.1], "wallaby": ["snort", 1.5],
	"wombat": ["grunt", 1.1], "puma": ["scream", 1.0], "lynx": ["scream", 1.2], "jaguar": ["cat", 0.8], "tiger": ["cat", 0.65], "lion": ["cat", 0.6], "amur_leopard": ["cat", 0.9], "elephant": ["trumpet", 1.0],
	"rhino": ["snort", 0.6], "giraffe": ["snort", 0.9], "tapir": ["whistle", 1.7], "panda": ["bleat", 1.2]}

static var _kept := {}

static func _sfx(node: Node, w: AudioStream, db: float, pitch: float = 1.0) -> void:
	var s = node.get_node_or_null("/root/Sfx")
	if s != null and w != null and s.has_method("play_stream"):
		s.play_stream(w, db, pitch, "game")

static func shot(node: Node, power: int) -> void:
	_sfx(node, wave("shot%d" % power), 1.0 + power * 0.8, randf_range(0.97, 1.03))

static func beat(node: Node, db: float) -> void:
	_sfx(node, wave("beat"), db)

static func breath(node: Node, out: bool) -> void:
	_sfx(node, wave("breath"), -15.0, 0.85 if out else 1.1)

static func bird(node: Node, land: String) -> void:
	_sfx(node, wave("bird%d" % (randi() % 3)), randf_range(-27.0, -20.0), randf_range(0.8, 1.2) * {"jungle": 0.7, "outback": 0.6, "savanna": 0.8}.get(land, 1.0))

static func thump(node: Node, db: float) -> void:
	_sfx(node, wave("thump"), db)

## Its call, softer the further away it is. force: angry or frightened, close by.
static func voice(node: Node, id: String, d: float, force: float = 0.0) -> void:
	var c: Array = CALL.get(id, ["thump", 1.0])
	var db := -4.0 - d * 0.075 + force
	var p: float = c[1] * randf_range(0.95, 1.05)
	match c[0]:
		"howl":
			SoundLib.play(node, "wolf/howl_lone" if force <= 0.0 else "wolf/snarl", db - 4.0, "game", p)
		"growl":
			SoundLib.play(node, "wolf/snarl_growl", db + 3.0, "game", p)
		"cat":
			SoundLib.play(node, "creature/roar", db, "game", p)
		"pig":
			SoundLib.play(node, "creature/grunt", db, "game", p)
		_:
			_sfx(node, wave(c[0]), db - 3.0, p)

static func wind(node: Node, blow: float, db: float) -> AudioStreamPlayer:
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
	p.stream = wave("wind")
	p.volume_db = db + blow
	node.add_child(p)
	p.play()
	return p

static func wave(k: String) -> AudioStreamWAV:
	if not _kept.has(k):
		_kept[k] = _make(k)
	return _kept[k]

## What the animals of a region say, and what a hit needs: the files are read now, the voices that are worked out wait in _todo.
## Nothing of it may cost time in the middle of a hunt.
static var _todo: Array = []
static var _files: Array = []

static func hold(ids: Array, rifles: Array = []) -> void:
	_files.clear()
	var names := {"impact/soft_medium": 1, "impact/soft_heavy": 1, "impact/plank_medium": 1, "impact/punch_heavy": 1, "reward/coin_plingy": 1, "rpg/metal_latch": 1, "rpg/metal_click": 1, "rpg/cloth": 1,
		"impact/footstep_grass": 1, "impact/footstep_snow": 1}
	var waves := {"thump": 1, "beat": 1, "breath": 1, "wind": 1, "bird0": 1, "bird1": 1, "bird2": 1}
	for id in ids:
		match str(CALL.get(id, ["thump"])[0]):
			"howl":
				names["wolf/howl_lone"] = 1
				names["wolf/snarl"] = 1
			"growl":
				names["wolf/snarl_growl"] = 1
			"cat":
				names["creature/roar"] = 1
			"pig":
				names["creature/grunt"] = 1
			var k:
				waves[k] = 1
	for pw in rifles:
		waves["shot%d" % int(pw)] = 1
	for n in names:
		for p in SoundLib.takes(n):
			_files.append(load(p))
	_todo = waves.keys().filter(func(k): return not _kept.has(k))

## Works out one of them; false when there is none left.
static func make_one() -> bool:
	if _todo.is_empty():
		return false
	wave(_todo.pop_back())
	return true

static func _wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.001
	for v in buf:
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i] / peak * 0.9, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

## A voice: list of [seconds, pitch at its end, loudness at its end], harmonics, breath noise, shake (Hz, depth).
static func _throat(way: Array, start: float, harm: Array, air: float, shake: float = 0.0, deep: float = 0.0, rough: float = 0.0) -> AudioStreamWAV:
	var total := 0.0
	for s in way:
		total += s[0]
	var buf := PackedFloat32Array()
	buf.resize(int(total * RATE))
	var ph := 0.0
	var lp := 0.0
	var i := 0
	var f0 := start
	var a0 := 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for s in way:
		var n := int(s[0] * RATE)
		for k in n:
			if i >= buf.size():
				break
			var u := float(k) / n
			var t := float(i) / RATE
			var f: float = lerpf(f0, s[1], u) * (1.0 + deep * 0.05 * sin(TAU * shake * t))
			ph += TAU * f / RATE
			var v := 0.0
			for h in harm.size():
				v += sin(ph * (h + 1)) * harm[h]
			lp += (r.randf_range(-1.0, 1.0) - lp) * 0.3
			v = v * (1.0 - air) + lp * air * 2.0
			v *= 1.0 - deep * 0.5 * (0.5 + 0.5 * sin(TAU * shake * t))
			if rough > 0.0:
				v *= 1.0 - rough * absf(sin(ph * 0.25))
			buf[i] = v * lerpf(a0, s[2], u)
			i += 1
		f0 = s[1]
		a0 = s[2]
	return _wav(buf)

static func _make(k: String) -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	var r := RandomNumberGenerator.new()
	r.seed = 77
	if k.begins_with("shot"):
		var pw := int(k.substr(4))
		var n := int(RATE * (0.7 + 0.28 * pw))
		buf.resize(n)
		var lp := 0.0
		var lp2 := 0.0
		var deep := 0.4 + 0.25 * pw
		var tone := 78.0 - 7.0 * pw
		for i in n:
			var t := float(i) / RATE
			var noise := r.randf_range(-1.0, 1.0)
			lp += (noise - lp) * (0.20 - 0.02 * pw)
			lp2 += (noise - lp2) * 0.03
			var v := noise * exp(-t * 70.0) * 0.9 + (lp * exp(-t * (15.0 - 1.7 * pw)) * 1.4 + sin(t * TAU * tone) * exp(-t * 13.0) * 0.7) * deep
			if t > 0.34:
				v += lp2 * exp(-(t - 0.34) * 5.0) * 0.75 * deep
			if t > 0.8:
				v += lp2 * exp(-(t - 0.8) * 4.5) * 0.4 * deep
			buf[i] = v
		return _wav(buf)
	match k:
		"beat":
			buf.resize(int(RATE * 0.5))
			for i in buf.size():
				var t := float(i) / RATE
				buf[i] = sin(t * TAU * 48.0) * exp(-t * 28.0) + (0.7 * sin((t - 0.16) * TAU * 44.0) * exp(-(t - 0.16) * 30.0) if t > 0.16 else 0.0)
		"breath":
			buf.resize(int(RATE * 0.7))
			var lp := 0.0
			for i in buf.size():
				lp += (r.randf_range(-1.0, 1.0) - lp) * 0.25
				buf[i] = lp * sin(PI * i / buf.size())
		"thump":
			buf.resize(int(RATE * 0.3))
			for i in buf.size():
				var t := float(i) / RATE
				buf[i] = sin(t * TAU * 62.0) * exp(-t * 30.0) + (0.8 * sin((t - 0.12) * TAU * 60.0) * exp(-(t - 0.12) * 34.0) if t > 0.12 else 0.0)
		"wind":
			buf.resize(RATE * 4)
			var lp := 0.0
			for i in buf.size():
				lp += (r.randf_range(-1.0, 1.0) - lp) * 0.02
				buf[i] = lp * (0.6 + 0.4 * sin(TAU * 0.25 * i / RATE))
			var fade := int(RATE * 0.2)                  # its end runs into its start
			for i in fade:
				buf[i] = lerpf(buf[buf.size() - fade + i], buf[i], float(i) / fade)
			buf.resize(buf.size() - fade)
			var w := _wav(buf)
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = buf.size()
			return w
		"bird0":
			return _throat([[0.02, 2700, 0.5], [0.12, 3900, 0.6], [0.02, 2600, 0.0], [0.04, 2600, 0.0], [0.02, 2700, 0.5], [0.12, 4000, 0.4], [0.03, 3000, 0.0]], 2600, [1.0], 0.02)
		"bird1":
			return _throat([[0.05, 3300, 0.5], [0.25, 3000, 0.5], [0.05, 2400, 0.4], [0.3, 2300, 0.4], [0.1, 2200, 0.0]], 3300, [1.0, 0.1], 0.02)
		"bird2":
			return _throat([[0.05, 1900, 0.5], [0.4, 1900, 0.5], [0.08, 1800, 0.0]], 1900, [1.0, 0.15], 0.03, 22.0, 1.0)
		"bugle":                                         # a bull elk: low growl, a long climbing whistle, down again
			return _throat([[0.25, 320, 0.5], [0.35, 900, 0.8], [0.30, 1500, 0.9], [0.8, 1550, 0.8], [0.35, 500, 0.3], [0.1, 300, 0.0]], 220, [1.0, 0.35, 0.18], 0.06)
		"roar":                                          # a red stag
			return _throat([[0.15, 130, 0.8], [0.9, 118, 1.0], [0.4, 92, 0.7], [0.15, 80, 0.0]], 95, [1.0, 0.8, 0.7, 0.55, 0.4, 0.3], 0.16, 0.0, 0.0, 0.5)
		"moan":
			return _throat([[0.2, 210, 0.7], [0.7, 240, 0.9], [0.4, 170, 0.5], [0.1, 150, 0.0]], 170, [1.0, 0.6, 0.35, 0.2], 0.08)
		"low":
			return _throat([[0.15, 105, 0.7], [0.8, 125, 1.0], [0.45, 92, 0.5], [0.1, 80, 0.0]], 90, [1.0, 0.7, 0.5, 0.35, 0.2], 0.12, 0.0, 0.0, 0.25)
		"grunt":
			return _throat([[0.04, 120, 1.0], [0.16, 95, 0.7], [0.05, 90, 0.0], [0.14, 90, 0.0], [0.04, 118, 0.9], [0.16, 90, 0.5], [0.05, 85, 0.0]], 110, [1.0, 0.7, 0.6, 0.4, 0.3], 0.2, 0.0, 0.0, 0.5)
		"bark":
			return _throat([[0.02, 520, 1.0], [0.14, 330, 0.8], [0.08, 260, 0.0]], 420, [1.0, 0.7, 0.5, 0.35, 0.2], 0.25, 0.0, 0.0, 0.3)
		"bleat":
			return _throat([[0.05, 400, 0.8], [0.6, 380, 0.8], [0.12, 330, 0.0]], 380, [1.0, 0.7, 0.5, 0.3], 0.08, 11.0, 1.0)
		"whistle":
			return _throat([[0.05, 1900, 0.7], [0.18, 2700, 0.9], [0.22, 1700, 0.5], [0.05, 1500, 0.0]], 1600, [1.0, 0.12], 0.05)
		"snort":
			return _throat([[0.03, 140, 1.0], [0.25, 100, 0.5], [0.15, 80, 0.0]], 150, [0.4, 0.3, 0.2], 0.8)
		"bray":
			return _throat([[0.12, 700, 0.8], [0.14, 420, 0.6], [0.12, 760, 0.8], [0.14, 420, 0.6], [0.12, 720, 0.7], [0.2, 350, 0.0]], 420, [1.0, 0.6, 0.4, 0.2], 0.12, 0.0, 0.0, 0.2)
		"scream":
			return _throat([[0.12, 620, 0.8], [0.6, 760, 1.0], [0.3, 480, 0.4], [0.08, 420, 0.0]], 420, [1.0, 0.8, 0.6, 0.4, 0.3], 0.15, 0.0, 0.0, 0.4)
		"trumpet":
			return _throat([[0.08, 480, 0.9], [0.7, 560, 1.0], [0.3, 400, 0.5], [0.08, 350, 0.0]], 300, [1.0, 0.9, 0.8, 0.6, 0.5, 0.4], 0.12, 31.0, 0.7)
	if buf.is_empty():
		buf.resize(64)
	return _wav(buf)

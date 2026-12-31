extends Node

## Wave Kings: practice ghosts. The player's best lap of each course is kept on the device and rides again, see-through,
## on every later practice lap there. (No server part: a ghost never leaves the phone.)
##
## A run = one point every EVERY seconds (place, heading, nose, what the boat was doing), packed small: 3-6 KB a lap.

const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const PATH := "user://wave_kings_ghosts.json"
const EVERY := 0.1
const POINT := 14              # bytes in a point
const VERSION := 2             # raise it when the courses or the boats' speed change: old ghosts then no longer count

var mine := {}                 # course id -> {"ms", "data" (text)}
var _rec := PackedByteArray()
var _next := 0.0

func _ready() -> void:
	load_file()

func load_file() -> void:
	mine = {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary and int(d.get("v", 0)) == VERSION and d.get("mine") is Dictionary:
			mine = d.mine

func _write() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"v": VERSION, "mine": mine}))

# ---------- recording ----------

func begin() -> void:
	_rec = PackedByteArray()
	_next = 0.0

## `secs` = time since the lap began.
func record(b, secs: float) -> void:
	if b.again_t > 0.0:      # over the finish of a one-way course, rolling out
		return
	while secs >= _next:
		_next += EVERY
		_add(b)

func _add(b) -> void:
	var at := _rec.size()
	_rec.resize(at + POINT)
	_rec.encode_s16(at, clampi(int(round(b.pos.x * 20.0)), -32767, 32767))
	_rec.encode_s16(at + 2, clampi(int(round(b.pos.y * 20.0)), -32767, 32767))
	_rec.encode_s16(at + 4, clampi(int(round(b.y * 100.0)), -32767, 32767))
	_rec.encode_s16(at + 6, int(round(wrapf(b.a, -PI, PI) * 10000.0)))
	_rec.encode_u16(at + 8, b.idx)
	_rec.encode_s8(at + 10, clampi(int(round(b.pitch * 60.0)), -127, 127))
	_rec.encode_u8(at + 11, (1 if b.air else 0) | (2 if b.crash_t > 0.0 else 0) | (4 if b.boosting else 0))
	_rec.encode_s8(at + 12, clampi(int(round(b.in_steer * 100.0)), -127, 127))
	_rec.encode_s8(at + 13, b.trick)

## A lap is over. Returns true when it is the best one on this device (it is then kept).
func finish(track: String, b, secs: float) -> bool:
	_add(b)
	var ms := int(round(secs * 1000.0))
	if mine.has(track) and int(mine[track].ms) <= ms:
		return false
	mine[track] = {"ms": ms, "data": pack(_rec)}
	_write()
	return true

static func pack(raw: PackedByteArray) -> String:
	return "%d:%s" % [raw.size(), Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))]

## The points of a run, or an empty array when the text is damaged (or too long to be a run).
static func unpack(text: String) -> PackedByteArray:
	var cut := text.find(":")
	var size := int(text.substr(0, cut)) if cut > 0 else 0
	if size < POINT * 2 or size > 200000 or size % POINT != 0:
		return PackedByteArray()
	var raw := Marshalls.base64_to_raw(text.substr(cut + 1)).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	return raw if raw.size() == size else PackedByteArray()

# ---------- playing back ----------

## Puts `b` (an engine Boat that nothing else moves) where the run was at time t. False once the run is over.
static func pose(b, raw: PackedByteArray, t: float, tr: Dictionary) -> bool:
	var n := raw.size() / POINT
	var f := maxf(t, 0.0) / EVERY
	var i := int(f)
	var over := i >= n - 1
	i = clampi(i, 0, n - 2)
	var u := clampf(f - i, 0.0, 1.0)
	var a := i * POINT
	var c := a + POINT
	var p0 := Vector2(raw.decode_s16(a), raw.decode_s16(a + 2)) / 20.0
	var p1 := Vector2(raw.decode_s16(c), raw.decode_s16(c + 2)) / 20.0
	var near := p0.distance_to(p1) < 12.0
	b.pos = p0.lerp(p1, u) if near else p0
	b.y = lerpf(raw.decode_s16(a + 4), raw.decode_s16(c + 4), u if near else 0.0) / 100.0
	b.a = lerp_angle(raw.decode_s16(a + 6) / 10000.0, raw.decode_s16(c + 6) / 10000.0, u)
	b.f = p0.distance_to(p1) / EVERY if near else 0.0
	b.vel = Vector2.from_angle(b.a) * b.f
	b.idx = clampi(raw.decode_u16(a + 8), 0, int(tr.n) - 1)
	b.s = float(b.idx)
	b.d = 0.0
	b.pitch = lerpf(raw.decode_s8(a + 10), raw.decode_s8(c + 10), u) / 60.0
	var what := raw.decode_u8(a + 11)
	b.air = what & 1 != 0
	if what & 2:
		b.crash_t = maxf(b.crash_t - 0.016, 0.02) if b.crash_t > 0.0 else 1.75
	else:
		b.crash_t = 0.0
	b.boosting = what & 4 != 0
	b.in_steer = raw.decode_s8(a + 12) / 100.0
	var trick := clampi(raw.decode_s8(a + 13), -1, 6)
	if trick != b.trick:
		b.trick = trick
		b.trick_t = 0.0
	elif trick >= 0:
		b.trick_t += 0.016
	return not over

func of(track: String) -> Array:
	var g: Dictionary = mine.get(track, {})
	var raw := unpack(str(g.get("data", ""))) if not g.is_empty() else PackedByteArray()
	return [{"kind": "best", "ms": int(g.ms), "raw": raw}] if not raw.is_empty() else []

func best_ms(track: String) -> int:
	return int((mine.get(track, {}) as Dictionary).get("ms", 0))

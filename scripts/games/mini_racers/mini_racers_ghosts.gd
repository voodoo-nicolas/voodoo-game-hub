extends Node

## Mini Racers: Time Trial ghosts (from Road Rage, 2026-12-31). The player's best run on each track is kept on the device and
## drives again, see-through, in later trials. With the server's part in place (supabase/migrations/
## 20261226000000_race_ghosts.sql) the world's fastest run and the fastest one by the dev team drive along too, and
## a signed-in player's own best is sent up. Without it, or offline, only the own ghost shows: nothing is made up.
##
## A run = one point every EVERY seconds (place, heading, what the kart was doing), packed small: about 4 KB for a
## short track, 12 KB for a long one.

const PATH := "user://mini_racers_ghosts.json"
const EVERY := 0.2
const POINT := 14              # bytes in a point
const VERSION := 3             # raise it when the courses or the cars' speed change: old ghosts then no longer count
const KINDS := ["mine", "world", "dev"]
## The server part (race_ghosts) takes only Road Rage so far; true once its SQL knows "mini_racers" too (ask the owner).
const SERVER := false

var mine := {}                 # track id -> {"ms", "data" (text)}
var away := {}                 # track id -> {"world": {...}, "dev": {...}} as the server sent them
var _asked := {}               # track id -> when (ms)
var _want := ""
signal arrived(track: String)

# the run being recorded
var _rec := PackedByteArray()
var _next := 0.0

func _ready() -> void:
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
	_kept.clear()

func record(k, t: float) -> void:
	while t >= _next:
		_next += EVERY
		_add(k)

func _add(k) -> void:
	var at := _rec.size()
	_rec.resize(at + POINT)
	_rec.encode_s16(at, clampi(int(round(k.pos.x * 20.0)), -32767, 32767))
	_rec.encode_s16(at + 2, clampi(int(round(k.pos.y * 20.0)), -32767, 32767))
	_rec.encode_s16(at + 4, clampi(int(round(k.y * 100.0)), -32767, 32767))
	_rec.encode_s16(at + 6, int(round(wrapf(k.a, -PI, PI) * 10000.0)))
	_rec.encode_u16(at + 8, k.idx)
	_rec.encode_u8(at + 10, k.drift + 1)
	_rec.encode_u8(at + 11, (1 if k.boost_t > 0.0 else 0) | (2 if k.fall_t > 0.0 else 0) | (4 if k.flip_t > 0.0 or k.spin_t > 0.0 else 0))
	_rec.encode_u8(at + 12, 1 if k.air > 0.05 else 0)
	_rec.encode_s8(at + 13, clampi(int(round(k.vy * 5.0)), -127, 127))

## The run is over. Returns true when it is the best one on this device (it is then kept, and sent up).
func finish(track: String, k, secs: float) -> bool:
	_add(k)
	var ms := int(round(secs * 1000.0))
	if mine.has(track) and int(mine[track].ms) <= ms:
		return false
	mine[track] = {"ms": ms, "data": pack(_rec)}
	_write()
	_send(track)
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

## Puts `k` (an engine Kart that nothing else moves) where the run was at time t. False once the run is over.
static func pose(k, raw: PackedByteArray, t: float, tr: Dictionary) -> bool:
	var n := raw.size() / POINT
	var f := maxf(t, 0.0) / EVERY
	var i := int(f)
	var over := i >= n - 1
	i = clampi(i, 0, n - 2)
	var u := clampf(f - i, 0.0, 1.0)
	var a := i * POINT
	var b := a + POINT
	var p0 := Vector2(raw.decode_s16(a), raw.decode_s16(a + 2)) / 20.0
	var p1 := Vector2(raw.decode_s16(b), raw.decode_s16(b + 2)) / 20.0
	k.pos = p0.lerp(p1, u) if p0.distance_to(p1) < 30.0 else p0
	k.y = lerpf(raw.decode_s16(a + 4), raw.decode_s16(b + 4), u) / 100.0
	k.a = lerp_angle(raw.decode_s16(a + 6) / 10000.0, raw.decode_s16(b + 6) / 10000.0, u)
	k.f = p0.distance_to(p1) / EVERY
	k.idx = clampi(raw.decode_u16(a + 8), 0, int(tr.n) - 1)
	k.drift = clampi(int(raw.decode_u8(a + 10)) - 1, -1, 1)
	var what := raw.decode_u8(a + 11)
	k.boost_t = 0.4 if what & 1 else 0.0
	k.air = 0.1 if raw.decode_u8(a + 12) == 1 else 0.0
	k.vy = raw.decode_s8(a + 13) / 5.0
	return not over

## The ghosts to race on a track: [{"kind", "ms", "name", "raw"}], the same run never twice.
func of(track: String) -> Array:
	var out: Array = []
	for kind in KINDS:
		var g: Dictionary = mine.get(track, {}) if kind == "mine" else (away.get(track, {}) as Dictionary).get(kind, {})
		if g.is_empty() or (kind != "mine" and bool(g.get("me", false))):
			continue
		var twin := false
		for o in out:
			twin = twin or (kind == "dev" and o.kind == "world" and int(o.ms) == int(g.ms))
		var raw := unpack(str(g.get("data", "")))
		if not twin and not raw.is_empty():
			out.append({"kind": kind, "ms": int(g.ms), "name": str(g.get("name", "")), "raw": raw})
	return out

## The same list without the runs, kept for the HUD (which asks every frame).
var _kept := {}
func of_cached(track: String) -> Array:
	if not _kept.has(track):
		_kept[track] = of(track)
	return _kept[track]

func best_ms(track: String, kind: String) -> int:
	if kind == "mine":
		return int((mine.get(track, {}) as Dictionary).get("ms", 0))
	return int(((away.get(track, {}) as Dictionary).get(kind, {}) as Dictionary).get("ms", 0))

# ---------- the server ----------

func _auth() -> Node:
	var a := get_node_or_null("/root/Auth")
	return a if SERVER and a != null and a.has_method("db_call") and a.has_method("is_logged_in") and a.is_logged_in() else null

static func key(track: String) -> String:
	return "%s/%d" % [track, VERSION]

## Asks for the world's and the dev team's best run on a track (at most every ten minutes each).
func fetch(track: String) -> void:
	var a := _auth()
	if a == null or (_asked.has(track) and Time.get_ticks_msec() - int(_asked[track]) < 600000) or _want != "":
		return
	_asked[track] = Time.get_ticks_msec()
	_want = track
	a.db_call("race_ghosts_top", {"p_game": "mini_racers", "p_track": key(track)}, _on_top)

func _on_top(ok: bool, d) -> void:
	var track := _want
	_want = ""
	if not ok or not d is Dictionary:
		return      # (also on a server that does not have it yet)
	var got := {}
	for kind in ["world", "dev"]:
		var g = d.get(kind)
		if g is Dictionary and int(g.get("ms", 0)) > 0:
			got[kind] = g
	away[track] = got
	# a run made on another device of this player, better than the one here
	var m = d.get("mine")
	if m is Dictionary and int(m.get("ms", 0)) > 0 and (not mine.has(track) or int(m.ms) < int(mine[track].ms)) and not unpack(str(m.get("data", ""))).is_empty():
		mine[track] = {"ms": int(m.ms), "data": str(m.data)}
		_write()
	elif mine.has(track) and (not m is Dictionary or int(m.get("ms", 0)) <= 0 or int(mine[track].ms) < int(m.ms)):
		_send(track)      # made while signed out or offline
	arrived.emit(track)

func _send(track: String) -> void:
	var a := _auth()
	if a != null:
		a.db_call("race_ghost_put", {"p_game": "mini_racers", "p_track": key(track), "p_ms": int(mine[track].ms), "p_data": str(mine[track].data)}, _sent)

func _sent(_ok: bool, _d) -> void:
	pass

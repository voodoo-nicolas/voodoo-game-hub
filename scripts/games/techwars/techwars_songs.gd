extends RefCounted

## Rust Pilot: what is playing, and what you think of it. The music itself is the hub's (autoload Music, its tracks and its
## volume); this only reads the title, remembers your word for it and picks the next track by that. A song you want LESS of
## comes a fifth as often, one you want NEVER does not come at all, one you LIKE three times as often. Kept by title in
## user://music_taste.json ({title: -2 never, -1 less, 1 like}): any other game can read the same file.
## Older apps: no library or no title -> nothing is shown and the music plays as it always did.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const PATH := "user://music_taste.json"
const WORDS := ["NEVER", "LESS", "FINE", "LIKE"]
const LEVELS := [-2, -1, 0, 1]
const ODDS := {-2: 0.0, -1: 0.2, 0: 1.0, 1: 3.0}

var game: Node
var style := "techno"
var title := ""
var fresh := false               # a new title since the last look (the visor shows it)
var taste := {}
var _asked := 0                  # tries in a row to get away from a song
var _wait := 0.0

func _init(g: Node) -> void:
	game = g
	read()

## The hub's own Options menu writes the same file (since 2026-12-31): look again before using or changing it.
func read() -> void:
	taste = {}
	var d = SaveUtil.read(PATH)
	if d is Dictionary:
		for k in d:
			if d[k] is float or d[k] is int:
				taste[str(k)] = clampi(int(d[k]), -2, 1)

func _music():
	return game.get_node_or_null("/root/Music") if game.is_inside_tree() else null

## The name as people see it: some songs of the library still carry a file name.
static func nice(name_: String) -> String:
	if not "_" in name_:
		return name_
	var t := RegEx.create_from_string("^FA_FREE_\\d+_").sub(name_, "").replace("_", " ").replace("+", " + ")
	return t.left(1).to_upper() + t.substr(1)

func level(name_: String = title) -> int:
	return int(taste.get(name_, 0))

func rate(v: int) -> void:
	if title == "":
		return
	read()
	if v == 0:
		taste.erase(title)
	else:
		taste[title] = v
	SaveUtil.write(PATH, taste)
	if v == -2:
		next()

## The songs this style has on this device: [[title, index for Music.play]].
func _list(m) -> Array:
	var out := []
	var lib = m.get("library")
	if lib != null and lib.has_method("ready_tracks") and lib.has_method("setting_for"):
		var all: Array = lib.ready_tracks(style, lib.setting_for(game).genres)
		for i in all.size():
			out.append([str(all[i].get("title", "")), i])
	if out.is_empty():                                   # the built-in ones, four to a style
		for i in 4:
			out.append(["%s %d" % [style.capitalize(), i + 1], i])
	return out

func _now(m) -> String:
	if not m.has_method("now_playing"):
		return ""
	var key := str(m.get("_key"))
	if key.count(":") == 1 and key.get_slice(":", 0) in ["calm", "lively", "techno"]:
		return "%s %d" % [key.get_slice(":", 0).capitalize(), int(key.get_slice(":", 1)) + 1]
	return str(m.now_playing())

## Another song, by your taste, never the one that plays now (if there is another).
func next(fade: float = 1.0) -> void:
	var m = _music()
	if m == null:
		return
	read()
	var l := _list(m)
	var sum := 0.0
	for x in l:
		x.append(float(ODDS[level(x[0])]) * (0.0 if x[0] == title else 1.0))
		sum += x[2]
	if sum <= 0.0:                                       # nothing left that you like: silence, not that song again
		if level() == -2 and l.all(func(x): return level(x[0]) == -2):
			m.stop(fade)
			title = ""
			return
		m.play(style, game, -1, fade)
		return
	var pick := randf() * sum
	for x in l:
		pick -= x[2]
		if pick <= 0.0 and x[2] > 0.0:
			m.play(style, game, int(x[1]), fade)
			return

func start(p_style: String) -> void:
	style = p_style
	title = ""
	next(1.5)

## Every frame; a new title is noticed within half a second, also when the hub moves on to its next track by itself.
func tick(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.5
	var m = _music()
	if m == null:
		return
	var now := _now(m)
	if now == title or now == "":
		return
	title = now
	fresh = true
	read()
	if _asked < 4 and randf() > float(ODDS[level()]):     # one you did not want: on to another
		_asked += 1
		fresh = false
		next()
	else:
		_asked = 0

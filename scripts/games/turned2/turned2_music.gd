extends Node

## Turned (3D): which music plays where (owner 2027-01-02: "music must match the game"). Only the app's shared Music autoload
## plays it, real instruments out of its library: GOTHIC on the Landing, out of doors after dark, under the street, in church and
## with the old man and the Society; CLASSICAL piano at home, in the shops and by day; waltzes in the pub and the bakery.
## A track that is not on the phone yet is asked for and it stays quiet until it is there: never the app's made-up tones.

const GOTHIC := [["calm", "gothic"], ["lively", "gothic"]]      # one track of each for now: in turns, with the night's own sounds between them
const PIANO := [["calm", "classical"]]
const WALTZ := [["lively", "classical"]]
const DARK := ["sewer", "church", "crypt", "priest_house", "greenhouse", "night_road", "vampires", "devotees", "research", "sanatorium", "institute", "hunter_home", "shut_house", "loft", "sleeper"]
const DANCE := ["bar", "bakery"]
const PLAYS_S := 210.0                 # a gothic track, before it makes room for the night
const RESTS_S := 55.0

var game                               # turned2_game.gd: it owns the music, so it stops when she leaves the game
var _mood := ""
var _turn := 0
var _t := 0.0                          # > 0 = playing for so long, < 0 = quiet for so long
var _look := 0.0
var _waits := false                    # for a download

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

static func mood_of(place: String, indoor: bool, night: bool) -> String:
	if place == "" or place in DARK:
		return "gothic"
	if place in DANCE:
		return "waltz"
	return "piano" if indoor or not night else "gothic"

func _here() -> String:
	var w = game.world
	if w == null or not is_instance_valid(w) or w.area == null:
		return mood_of("", true, true)
	return mood_of(w.area.id, w.area.indoor, w.look.night > 0.5)

func _process(delta: float) -> void:
	if _t > 0.0:
		_t = maxf(0.0, _t - delta)
	elif _t < 0.0:
		_t = minf(0.0, _t + delta)
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.5
	var m := get_node_or_null("/root/Music")
	if m == null or m.get("library") == null or not m.library.has_method("ready_tracks"):
		return                                                  # (an app from before the library: nothing but tones in it)
	var mood := _here()
	if mood != _mood:
		_mood = mood
		_begin(m, 2.5)
	elif _waits and _t == 0.0:
		_begin(m, 2.5)
	elif mood == "gothic" and _t == 0.0:
		_turn += 1
		if _turn % 2 == 1:                                      # (even = a track, odd = the quiet after it)
			m.stop(7.0)
			_t = -RESTS_S
		else:
			_begin(m, 5.0)

func _begin(m: Node, fade: float) -> void:
	var list: Array = {"gothic": GOTHIC, "piano": PIANO, "waltz": WALTZ}[_mood]
	if _mood == "gothic" and _turn % 2 == 1:
		_turn += 1
	var q: Array = list[(_turn / 2) % list.size()]
	for i in list.size():                                       # (the other one, while this one is still on its way)
		if m.library.ready_tracks(q[0], [q[1]]).is_empty():
			q = list[(_turn / 2 + i) % list.size()]
	if m.library.ready_tracks(q[0], [q[1]]).is_empty():
		for t in m.library.candidates(q[0], [q[1]]).slice(0, 3):
			if str(t.get("genre", "")) == q[1]:
				m.library.want(t)
		m.stop(fade)
		_waits = true
		_t = -4.0
		return
	_waits = false
	_t = PLAYS_S
	m.play(q[0], game, -1, fade, q[1])

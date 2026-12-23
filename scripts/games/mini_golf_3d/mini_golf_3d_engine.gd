extends RefCounted

## Mini Golf 3D: the course list and scoring (no Nodes; headless-testable).
## The holes themselves are built in mini_golf_3d_world.gd from its piece kit.

## 2026-12-23 (owner: "make 9 more holes, then all 18 of those should be the first course, of
## several courses"): the game is a list of courses now. A course: an id (never renamed: it is in
## the save), a name, its holes in order. Course 1 is the old nine plus nine new ones. A new
## course = an entry here, its holes in the world script (_build_hole) and a backdrop there
## (THEMES). The Landing has a course row under PLAY when there is more than one course (course 2: 2026-12-23).
#const HOLES := [
#	{"name": "Up the Hill", "par": 2},
#	{"name": "Windmill Lane", "par": 3},
#	{"name": "Dogleg Dash", "par": 3},
#	{"name": "Double Decker", "par": 3},
#	{"name": "Slide Gates", "par": 3},
#	{"name": "Cloud Volcano", "par": 4},
#	{"name": "Loop the Loop", "par": 3},
#	{"name": "Sandy Shores", "par": 3},
#	{"name": "Grand Finale", "par": 4},
#]
const COURSES := [
	{"id": "candy", "name": "Candy Clouds", "holes": [
		{"name": "Up the Hill", "par": 2},
		{"name": "Windmill Lane", "par": 3},
		{"name": "Dogleg Dash", "par": 3},
		{"name": "Double Decker", "par": 3},
		{"name": "Slide Gates", "par": 3},
		{"name": "Cloud Volcano", "par": 4},
		{"name": "Loop the Loop", "par": 3},
		{"name": "Sandy Shores", "par": 3},
		{"name": "Island Green", "par": 4},   # was "Grand Finale" while it was the last hole
		{"name": "Pinball Alley", "par": 3},
		{"name": "Zigzag", "par": 4},
		{"name": "Leap of Faith", "par": 3},
		{"name": "Twin Mills", "par": 4},
		{"name": "Tightrope", "par": 4},
		{"name": "Spin Cycle", "par": 3},
		{"name": "Cascade", "par": 3},
		{"name": "Double Trouble", "par": 3},
		{"name": "Grand Finale", "par": 4},
	]},
	# 2026-12-23 (owner: "make course 2"): a pirate cove at sunset (holes: _course_cove in the world script)
	{"id": "cove", "name": "Pirate Cove", "holes": [
		{"name": "Gangplank", "par": 2},
		{"name": "Barrel Run", "par": 3},
		{"name": "Crab Walk", "par": 3},
		{"name": "Cannon Shot", "par": 3},
		{"name": "Rip Tide", "par": 3},
		{"name": "Smuggler's Tunnel", "par": 3},
		{"name": "Ship's Wheel", "par": 3},
		{"name": "Lighthouse Hill", "par": 4},
		{"name": "Broadside", "par": 4},
		{"name": "Dead Man's Drop", "par": 3},
		{"name": "Loop the Plank", "par": 3},
		{"name": "Treasure Island", "par": 4},
		{"name": "Crab Alley", "par": 4},
		{"name": "Whirlpool", "par": 3},
		{"name": "Powder Keg", "par": 3},
		{"name": "Crosscurrents", "par": 4},
		{"name": "The Old Mill", "par": 4},
		{"name": "Captain's Finale", "par": 5},
	]},
]
const MAX_STROKES := 10   # the ball is picked up after this many

var course := 0           # index into COURSES
var scores: Array = []    # strokes per finished hole

static func course_count() -> int:
	return COURSES.size()

static func course_index(id: String) -> int:
	for k in COURSES.size():
		if COURSES[k].id == id:
			return k
	return 0

static func holes_of(c := 0) -> Array:
	return COURSES[clampi(c, 0, COURSES.size() - 1)].holes

static func hole_count(c := 0) -> int:
	return holes_of(c).size()

static func hole_at(i: int, c := 0) -> Dictionary:
	var hs := holes_of(c)
	return hs[clampi(i, 0, hs.size() - 1)]

func course_id() -> String:
	return COURSES[course].id

func course_name() -> String:
	return COURSES[course].name

func holes() -> Array:
	return holes_of(course)

func reset(c := -1) -> void:
	if c >= 0:
		course = clampi(c, 0, COURSES.size() - 1)
	scores.clear()

func hole() -> int:
	return scores.size()

func done() -> bool:
	return scores.size() >= holes().size()

func record(strokes: int) -> void:
	scores.append(strokes)

func total() -> int:
	var t := 0
	for s in scores:
		t += int(s)
	return t

func par_so_far() -> int:
	var p := 0
	for k in mini(scores.size(), holes().size()):
		p += int(holes()[k].par)
	return p

static func course_par(c := 0) -> int:
	var p := 0
	for h in holes_of(c):
		p += int(h.par)
	return p

## English key for the result of one hole (translate at display time).
static func score_name(strokes: int, par: int) -> String:
	if strokes == 1:
		return "Hole in one!"
	match strokes - par:
		-3: return "Albatross!"
		-2: return "Eagle!"
		-1: return "Birdie!"
		0: return "Par"
		1: return "Bogey"
		2: return "Double bogey"
	return "Keep going!"

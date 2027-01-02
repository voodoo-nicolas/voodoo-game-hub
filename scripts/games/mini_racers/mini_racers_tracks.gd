extends RefCounted

## Mini Racers: the places, the courses and the cups as DATA. The courses themselves lie in games/mini_racers/house.bin:
## a toy track laid through real furnished rooms, drawn by hand in tools/mini_racers_zones.py and worked out and checked by
## tools/mini_racers_house.py (owner 2027-01-01: "more like a toy car track was laid down in a space"). build() reads one
## for the race engine and the 3D world. 1 unit = 2 cm of house: a car is 6 cm long, a table 75 cm = 37 units high.
##
## The way through the house: roof, attic, the parents' bedroom and closet, the kids' room, the bathroom, down the stairs,
## living room, office, kitchen, garden, back yard with the pool, and out through the hole in the fence. The last course of
## a zone ends in the door to the next one.
##
## A course: "place" (index into PLACES), "light" = time of day, "laps" where it is a lap (the others run one way),
## "chase" = the cat comes after the field in its cup, and it is one of the courses of the Cat Chase.
## Samples of a one-way course count from the start line: 0 .. "finish" is the race, then RUN samples to roll out on
## ("seam" is the last), and the LEAD samples behind the start line close the list, so that -5 means five samples before
## the start here as on a lap. Nothing joins the seam to what follows it.
## Names are shown through tr() by the game (tools/i18n/es.json).

const HOUSE := "res://games/mini_racers/house.bin"
const STEP := 2.0
## Which shape the courses have (best times and a race kept in the middle belong to one shape): +1 whenever they change.
const VERSION := 3       # 3 (2027-01-01): the whole house laid out anew · 2 (2026-12-31): boost pads for the presents
const RUN := 32          # (house.bin has its own LEAD; both only change together with tools/mini_racers_house.py)
const LOOP_MIN := 17.0   # units/s a car keeps in a loop at least: it never falls out of one

## What a road lies on: top speed, grip, turning, how much it shakes, and what it throws up (the picture's part).
const SURF := {
	"track": {"top": 1.0, "grip": 1.0, "turn": 1.0, "shake": 0.0}, "table": {"top": 1.0, "grip": 1.0, "turn": 1.0, "shake": 0.0},
	"wood": {"top": 1.0, "grip": 0.95, "turn": 1.0, "shake": 0.03}, "tiles": {"top": 0.97, "grip": 0.8, "turn": 1.0, "shake": 0.14},
	"cloth": {"top": 0.94, "grip": 1.0, "turn": 1.0, "shake": 0.05}, "stone": {"top": 0.96, "grip": 0.9, "turn": 1.0, "shake": 0.22},
	"dirt": {"top": 0.80, "grip": 0.42, "turn": 0.84, "shake": 0.42}, "rock": {"top": 0.68, "grip": 0.6, "turn": 0.78, "shake": 0.9},
	"grass": {"top": 0.78, "grip": 0.55, "turn": 0.86, "shake": 0.3}}

const PLACES := [
	{"id": "attic", "name": "Roof & Attic", "short": "Attic", "icon": "🕸", "color": "a98cff"},
	{"id": "bedroom", "name": "Bedroom & Closet", "short": "Bedroom", "icon": "🛏", "color": "ff9ab0"},
	{"id": "play", "name": "Kids' Room", "short": "Kids' Room", "icon": "🧸", "color": "ff5fa8"},
	{"id": "bath", "name": "Bath & Stairs", "short": "Bathroom", "icon": "🛁", "color": "4ac8ff"},
	{"id": "living", "name": "Living Room", "short": "Living Room", "icon": "🛋", "color": "ff6a4a"},
	{"id": "office", "name": "Home Office", "short": "Office", "icon": "🖥", "color": "b8d24a"},
	{"id": "kitchen", "name": "Kitchen", "short": "Kitchen", "icon": "🍳", "color": "ffb43c"},
	{"id": "garden", "name": "Garden", "short": "Garden", "icon": "🌿", "color": "5fd24a"},
	{"id": "yard", "name": "Back Yard & Pool", "short": "Back Yard", "icon": "🏊", "color": "2fc8c0"},
]

const TRACKS := [
	{"id": "rooftop", "name": "Rooftop Run", "place": 0, "light": "dusk"},
	{"id": "cobweb", "name": "Cobweb Attic", "place": 0, "light": "dusk"},
	{"id": "hatch", "name": "Down the Hatch", "place": 0, "light": "evening"},
	{"id": "bedspring", "name": "Bedspring Bounce", "place": 1, "light": "morning"},
	{"id": "closet", "name": "Closet Dash", "place": 1, "light": "evening"},
	{"id": "hallway", "name": "Tiptoe Trail", "place": 1, "light": "evening", "chase": true},
	{"id": "toybox", "name": "Toybox Loops", "place": 2, "light": "day"},
	{"id": "blocks", "name": "Block City", "place": 2, "light": "day", "laps": 3},
	{"id": "underbed", "name": "Under the Bed", "place": 2, "light": "dark"},
	{"id": "tub", "name": "Tub Run", "place": 3, "light": "day"},
	{"id": "bubbles", "name": "Bubble Bath", "place": 3, "light": "morning"},
	{"id": "stairs", "name": "Stairway Drop", "place": 3, "light": "evening"},
	{"id": "sofa", "name": "Sofa Summit", "place": 4, "light": "evening"},
	{"id": "movie", "name": "Movie Night", "place": 4, "light": "tv", "laps": 2},
	{"id": "rug", "name": "Rug Rally", "place": 4, "light": "day"},
	{"id": "desk", "name": "Desk Job", "place": 5, "light": "morning"},
	{"id": "shelves", "name": "Paper Trail", "place": 5, "light": "day"},
	{"id": "overtime", "name": "Overtime", "place": 5, "light": "night"},
	{"id": "crumbs", "name": "Crumb Circuit", "place": 6, "light": "morning", "laps": 2},
	{"id": "table", "name": "Dinner Table", "place": 6, "light": "day"},
	{"id": "backdoor", "name": "Back Door Dash", "place": 6, "light": "evening", "chase": true},
	{"id": "veggies", "name": "Veggie Patch", "place": 7, "light": "day"},
	{"id": "anthill", "name": "Ant Hill Trail", "place": 7, "light": "evening"},
	{"id": "getaway", "name": "Garden Getaway", "place": 7, "light": "day", "chase": true},
	{"id": "backyard", "name": "Backyard Dash", "place": 8, "light": "day"},
	{"id": "pool", "name": "Pool Party", "place": 8, "light": "day", "laps": 2},
	{"id": "fence", "name": "Through the Fence", "place": 8, "light": "evening"},
]

## The campaign: zone after zone down through the house, then the whole house once more, mirrored. "ko": which races are a Knockout;
## "bonus": the course of the Coin Rush that closes it. Reach the top three of one to open the next.
const CUPS := [
	{"id": "attic", "name": "Attic Cup", "tracks": [0, 1, 2], "bonus": 1, "top": 25.0, "skill": 0.86, "class": 0, "ko": []},
	{"id": "bedroom", "name": "Bedroom Cup", "tracks": [3, 4, 5], "bonus": 3, "top": 26.0, "skill": 0.88, "class": 0, "ko": []},
	{"id": "play", "name": "Playroom Cup", "tracks": [6, 7, 8], "bonus": 7, "top": 27.0, "skill": 0.91, "class": 0, "ko": []},
	{"id": "bath", "name": "Bathroom Cup", "tracks": [9, 10, 11], "bonus": 10, "top": 28.0, "skill": 0.93, "class": 1, "ko": [1]},
	{"id": "living", "name": "Living Room Cup", "tracks": [12, 13, 14], "bonus": 13, "top": 29.0, "skill": 0.95, "class": 1, "ko": []},
	{"id": "office", "name": "Office Cup", "tracks": [15, 16, 17], "bonus": 15, "top": 30.0, "skill": 0.96, "class": 1, "ko": [2]},
	{"id": "kitchen", "name": "Kitchen Cup", "tracks": [18, 19, 20], "bonus": 18, "top": 31.0, "skill": 0.97, "class": 1, "ko": []},
	{"id": "garden", "name": "Garden Cup", "tracks": [21, 22, 23], "bonus": 21, "top": 32.0, "skill": 0.98, "class": 2, "ko": []},
	{"id": "yard", "name": "Back Yard Cup", "tracks": [24, 25, 26], "bonus": 25, "top": 33.0, "skill": 0.99, "class": 2, "ko": []},
	{"id": "house", "name": "Whole House Cup", "tracks": [0, 11, 14, 20, 22, 26], "bonus": 6, "top": 33.5, "skill": 1.0, "class": 2, "ko": [2], "mirror": true},
]

static func count() -> int:
	return TRACKS.size()

## The courses of a place.
static func courses_of(place: int) -> Array:
	return range(TRACKS.size()).filter(func(i): return int(TRACKS[i].place) == place)

## Does it run from one end of the room to the other, instead of round and round?
static func is_open(index: int) -> bool:
	return not TRACKS[index].has("laps")

## Is it one of the Cat Chase's?
static func is_chase(index: int) -> bool:
	return bool(TRACKS[index].get("chase", false))

static func chases() -> Array:
	return range(TRACKS.size()).filter(is_chase)

## The course after this one; in a Cat Chase the next one of its own.
static func after(index: int, chase: bool = false) -> int:
	var i := (index + 1) % TRACKS.size()
	while chase and not is_chase(i):
		i = (i + 1) % TRACKS.size()
	return i

static func place_of(index: int) -> Dictionary:
	return PLACES[int(TRACKS[index].place)]

static func laps_of(index: int) -> int:
	return int(TRACKS[index].get("laps", 1))

## The race-th race of a cup: {track, mirror, laps, ko}.
static func race_of(cup: int, race: int) -> Dictionary:
	var c: Dictionary = CUPS[cup]
	var ti := int(c.tracks[race])
	var ko: bool = (c.ko as Array).has(race)
	return {"track": ti, "mirror": bool(c.get("mirror", false)), "laps": laps_of(ti), "ko": ko, "cat": is_chase(ti) and not ko}

# ---------- the file ----------

static var _head: Dictionary = {}
static var _blob := PackedByteArray()

static func house() -> Dictionary:
	if _head.is_empty():
		var f := FileAccess.open(HOUSE, FileAccess.READ)
		if f == null:
			return {}
		f.get_32()
		_head = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		_blob = f.get_buffer(f.get_length() - f.get_position())
	return _head

static func build(index: int, mirror: bool = false) -> Dictionary:
	var flip := -1.0 if mirror else 1.0
	var def: Dictionary = TRACKS[index]
	var h: Dictionary = house()
	var c: Dictionary = h.courses[def.id]
	var n := int(c.n)
	var at_ := int(c.at)
	var half := float(h.half)
	var open := is_open(index)
	var fl := _blob.slice(at_, at_ + n * 32).to_float32_array()       # pos 3, up 3, rise, lims
	var by := at_ + n * 32
	var pos := PackedVector3Array()
	var up := PackedVector3Array()
	for i in n:
		pos.append(Vector3(fl[i * 3], fl[i * 3 + 1], fl[i * 3 + 2] * flip))
		up.append(Vector3(fl[n * 3 + i * 3], fl[n * 3 + i * 3 + 1], fl[n * 3 + i * 3 + 2] * flip))
	var rail := _blob.slice(by + n * 3, by + n * 4)
	var seam := int(c.finish) + int(h.run) - 1 if open else -1
	var dir := PackedVector2Array()
	var right := PackedVector2Array()
	var curv := PackedFloat32Array()
	var step := float(c.step)
	for i in n:
		var a := pos[(i - 1 + n) % n] if not open or i != seam + 1 else pos[i]
		var b := pos[(i + 1) % n] if i != seam else pos[i]
		dir.append(Vector2(b.x - a.x, b.z - a.z).normalized())
	# a loop goes straight on all the way round
	var loops: Array = []
	for i in n:
		if rail[i] == 1:
			if rail[i - 1] == 0:
				loops.append({"i": i, "n": 0, "y": pos[i].y})
			loops[-1].n += 1
			dir[i] = dir[i - 1] if rail[i - 1] == 1 else Vector2(pos[i - 2].x, pos[i - 2].z).direction_to(Vector2(pos[i - 1].x, pos[i - 1].z))
	for i in n:
		if rail[i] == 0 and (rail[i - 1] == 1 or rail[(i + 1) % n] == 1):
			dir[i] = dir[(i + 1) % n] if rail[(i + 1) % n] == 1 else dir[i - 1]
		right.append(Vector2(-dir[i].y, dir[i].x))
	for i in n:
		curv.append(dir[(i - 1 + n) % n].angle_to(dir[(i + 1) % n]) / (2.0 * step))
	if open:
		for k in range(-1, 3):
			curv[posmod(seam + k, n)] = 0.0
	var t := {"n": n, "open": open, "seam": seam, "finish": int(c.finish) if open else n, "pos": pos, "up": up, "dir": dir, "right": right, "curv": curv, "step": step, "length": n * step,
		"index": index, "mirror": mirror, "flip": flip, "half": half, "width": half * 2.0, "limit": half + 5.0, "laps": laps_of(index), "room": str(c.room), "loops": loops, "rail": rail}
	for key in ["id", "name", "place", "light"]:
		t[key] = def[key]
	t["rise"] = fl.slice(n * 6, n * 7)       # what a jump's ramp adds to the road's height
	t["lims"] = fl.slice(n * 7, n * 8)       # how far from the middle a car can go
	t["surf"] = _blob.slice(by, by + n)      # index into "surfs"
	t["surfs"] = h.surf
	t["fall"] = _blob.slice(by + n, by + n * 2)       # no side wall here: you drop off
	t["hole"] = _blob.slice(by + n * 2, by + n * 3)
	t["jumps"] = (c.jumps as Array).map(func(q): return {"i": int(q[0]), "gap": int(q[1]), "h": float(q[2])})
	t["stands"] = c.stands
	var boosts: Array = []
	for b in c.pads:
		var side := float(b[1])
		if side == 0.0:             # never in the middle of everybody's line: you go and fetch it
			side = [0.62, -0.62, 0.0, -0.5, 0.5][(boosts.size() + index) % 5]
		boosts.append({"i": int(b[0]), "d": side * (half - 2.6) * flip})
	t["boosts"] = boosts
	var mud: Array = []
	for z in c.spots:
		mud.append({"i": int(z[0]), "d": clampf(float(z[1]) * half, -half + float(z[2]) * 0.7, half - float(z[2]) * 0.7) * flip, "r": float(z[2]), "kind": str(z[3])})
	t["mud"] = mud
	t["beasts"] = c.beasts
	t["checks"] = _checks(t)
	return t

## Checkpoints of a lap as samples: every 330 units or so, on a straight, off the pads, jumps and loops.
static func _checks(t: Dictionary) -> Array:
	var n: int = t.finish
	var many := clampi(int(round(float(n) * STEP / 330.0)) - 1, 2, 5)
	var out: Array = []
	for c in many:
		var want := int(float(c + 1) * n / (many + 1))
		var best := want
		var best_s := -INF
		for off in range(-50, 51, 2):
			var i := want + off
			var s := -absf(off) * 0.1 - absf(float(t.curv[i])) * 150.0
			for b in t.boosts:
				if absf(int(b.i) - i) < 7.0:
					s -= 30.0
			for q in t.jumps:
				if i > int(q.i) - 12 and i < int(q.i) + 22:
					s -= 60.0
			for q in t.loops:
				if i > int(q.i) - 16 and i < int(q.i) + int(q.n) + 10:
					s -= 90.0
			if s > best_s:
				best_s = s
				best = i
		out.append(best)
	return out

## A point `d` units right of the middle at sample fi (a fraction is fine), on the road's surface.
static func at(t: Dictionary, fi: float, d: float) -> Vector3:
	var n: int = t.n
	var i := int(floor(fi))
	var u := fi - i
	var a := posmod(i, n)
	var b := posmod(i + 1, n)
	if a == int(t.seam):             # the end of a one-way course: nothing follows
		b = a
	var p: Vector3 = t.pos[a].lerp(t.pos[b], u)
	var r: Vector2 = t.right[a].lerp(t.right[b], u)
	# a cliff, or the lip of a jump, is a step and not a slope
	if absf(t.pos[a].y - t.pos[b].y) > 1.9 and t.rail[a] == 0:
		p.y = t.pos[a].y
	var ra := float(t.rise[a])
	var rb := float(t.rise[b])
	p.y += ra if rb < ra - 1.0 else lerpf(ra, rb, u)
	return Vector3(p.x + r.x * d, p.y, p.z + r.y * d)

## Which way is up for the road at sample fi (a loop turns it over).
static func up_at(t: Dictionary, fi: float) -> Vector3:
	var i := int(floor(fi))
	return (t.up[posmod(i, int(t.n))] as Vector3).lerp(t.up[posmod(i + 1, int(t.n))], fi - i).normalized()

static func surf_at(t: Dictionary, i: int) -> String:
	return str(t.surfs[t.surf[posmod(i, int(t.n))]])

static func room_of(t: Dictionary) -> Dictionary:
	return house().rooms[t.room]

## The floor's height at a spot of the room: a roof, humps in the lawn (the same sum as ground_of() in tools/mini_racers_house.py).
static func floor_at(t: Dictionary, x: float, z: float) -> float:
	var r: Dictionary = room_of(t)
	z *= float(t.flip)
	var y := 0.0
	if r.has("roof"):
		y = float(r.roof[1]) - absf(z - float(r.roof[0])) * float(r.roof[2])
	for q in r.get("hills", []):
		var u := maxf(0.0, 1.0 - ((x - float(q[0])) * (x - float(q[0])) + (z - float(q[1])) * (z - float(q[1]))) / (float(q[2]) * float(q[2])))
		y += float(q[3]) * u * u
	return y

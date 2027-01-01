extends RefCounted

## Mini Racers: the places, the courses and the cups as DATA, and the builder that turns a course's control points
## (mini_racers_courses.gd, drawn by tools/mini_racers_courses.py) into an evenly spaced centre line the race engine and
## the 3D world share. 1 unit = 2 cm of house: a car is 6 cm long, a table 75 cm = 37 units high.
##
## A course: "place" (index into PLACES), "road" = what it is laid out with (see mini_racers_road.gdshader), "light" = time
## of day, "beasts" = the animals and rolling things on it as [kind, lap fraction, extra] (mini_racers_beasts.gd),
## "wet" = slow sticky patches as [lap fraction, sideways in road widths, radius].
## "open": a one-way course, from one end of the room to a mouse hole at the other, with the cat behind the field (Cat
## Chase, owner 2026-12-31). Its samples still count from the start line: 0 .. "finish" is the race, then RUN samples to
## roll out on ("seam" is the last), and the LEAD samples behind the start line close the list, so that -5 means five
## samples before the start here as on a lap. Nothing joins the seam to what follows it.
## Names are shown through tr() by the game (tools/i18n/es.json).

const Courses = preload("res://scripts/games/mini_racers/mini_racers_courses.gd")

const STEP := 2.0
## Which shape the laps have (best times and a race kept in the middle belong to one shape): +1 whenever they change.
const VERSION := 2       # 2 (2026-12-31): no more things to throw, a boost pad where each row of presents stood
const SHOULDER := 6.0    # the slow strip between the road and the bumpers, where the road lies on the floor
const RAISED := 1.2      # a road higher than this has no shoulder: you fall off
const LIP := 5           # samples a jump's ramp is long
const LIP_H := 2.2       # and how high
const LEAD := 42         # one-way courses: tools/mini_racers_courses.py has the same two
const RUN := 32

## The rooms of the house and what is behind it.
const PLACES := [
	{"id": "kitchen", "name": "Kitchen", "icon": "🍳", "color": "ffb43c"},
	{"id": "living", "name": "Living Room", "icon": "🛋", "color": "ff6a4a"},
	{"id": "play", "name": "Playroom", "icon": "🧸", "color": "ff5fa8"},
	{"id": "bath", "name": "Bathroom", "icon": "🛁", "color": "4ac8ff"},
	{"id": "attic", "name": "Attic", "icon": "🕸", "color": "a98cff"},
	{"id": "garden", "name": "Garden", "icon": "🌿", "color": "5fd24a"},
]

const TRACKS := [
	{"id": "crumbs", "name": "Crumb Circuit", "place": 0, "road": "paper", "light": "morning", "width": 13.0, "grip": 1.0,
		"beasts": [["roller", 0.33, "orange"], ["ants", 0.62], ["roller", 0.84, "tomato"]], "wet": [[0.47, 0.22, 2.6, "jam"], [0.73, -0.2, 2.4, "jam"]]},
	{"id": "table", "name": "Breakfast Table", "place": 0, "road": "cloth", "light": "morning", "width": 13.0, "grip": 1.0, "on": "table",
		"beasts": [["cat", 0.62, "table"], ["roller", 0.33, "orange"], ["ladybug", 0.86]], "wet": [[0.14, 0.2, 2.6, "honey"], [0.5, -0.22, 2.4, "jam"]]},
	{"id": "midnight", "name": "Midnight Snack", "place": 0, "road": "paper", "light": "night", "width": 13.0, "grip": 1.0,
		"beasts": [["roach", 0.2], ["roach", 0.42], ["ants", 0.72], ["roach", 0.88]], "wet": [[0.33, -0.2, 2.4, "honey"]]},
	{"id": "rug", "name": "Rug Rally", "place": 1, "road": "wood", "light": "day", "width": 13.5, "grip": 1.0,
		"beasts": [["vacuum", 0.38], ["ladybug", 0.62], ["cat", 0.86]], "wet": []},
	{"id": "sofa", "name": "Sofa Summit", "place": 1, "road": "books", "light": "evening", "width": 13.0, "grip": 1.0,
		"beasts": [["dog", 0.62], ["roller", 0.84, "ball"]], "wet": []},
	{"id": "movie", "name": "Movie Night", "place": 1, "road": "wood", "light": "tv", "width": 13.0, "grip": 1.0,
		"beasts": [["cat", 0.22], ["roller", 0.42, "ball"], ["roach", 0.78]], "wet": [[0.6, 0.2, 2.6, "soda"]]},
	{"id": "toybox", "name": "Toybox Loop", "place": 2, "road": "plastic", "light": "day", "width": 13.0, "grip": 1.0,
		"beasts": [["train", 0.32], ["roller", 0.55, "ball"], ["train", 0.78]], "wet": []},
	{"id": "blocks", "name": "Block City", "place": 2, "road": "plastic", "light": "day", "width": 13.0, "grip": 1.0,
		"beasts": [["dog", 0.27], ["roller", 0.68, "marble"], ["ladybug", 0.8]], "wet": []},
	{"id": "underbed", "name": "Under the Bed", "place": 2, "road": "plastic", "light": "dark", "width": 13.0, "grip": 1.0,
		"beasts": [["roach", 0.2], ["spider", 0.44], ["roller", 0.62, "marble"], ["roach", 0.82]], "wet": []},
	{"id": "bubbles", "name": "Bubble Bath", "place": 3, "road": "towel", "light": "morning", "width": 13.5, "grip": 0.8,
		"beasts": [["drip", 0.2], ["roller", 0.5, "ball"], ["drip", 0.74]], "wet": [[0.36, 0.2, 2.8, "soap"], [0.86, -0.2, 2.6, "soap"]]},
	{"id": "tub", "name": "Tub Run", "place": 3, "road": "planks", "light": "day", "width": 13.0, "grip": 0.86,
		"beasts": [["drip", 0.15], ["cat", 0.3], ["drip", 0.88]], "wet": [[0.22, -0.2, 2.6, "soap"]]},
	{"id": "towels", "name": "Towel Turnpike", "place": 3, "road": "towel", "light": "evening", "width": 13.5, "grip": 0.9,
		"beasts": [["snail", 0.22], ["drip", 0.45], ["roach", 0.8]], "wet": [[0.6, 0.2, 2.8, "soap"]]},
	{"id": "cobweb", "name": "Cobweb Attic", "place": 4, "road": "planks", "light": "dusk", "width": 13.0, "grip": 1.0,
		"beasts": [["spider", 0.2], ["roach", 0.4], ["spider", 0.8]], "wet": [[0.33, 0.2, 2.8, "web"], [0.9, -0.2, 2.6, "web"]]},
	{"id": "trunks", "name": "Dusty Trunks", "place": 4, "road": "books", "light": "evening", "width": 13.0, "grip": 1.0,
		"beasts": [["cat", 0.15], ["roller", 0.5, "ball"], ["roach", 0.92]], "wet": [[0.44, 0.2, 2.6, "web"]]},
	{"id": "rafters", "name": "Rafter Run", "place": 4, "road": "planks", "light": "night", "width": 13.0, "grip": 1.0,
		"beasts": [["roach", 0.14], ["spider", 0.88]], "wet": [[0.8, -0.2, 2.6, "web"]]},
	{"id": "greenhouse", "name": "Greenhouse Run", "place": 5, "road": "planks", "light": "day", "width": 13.0, "grip": 1.0,
		"beasts": [["ants", 0.2], ["roller", 0.42, "tomato"], ["snail", 0.68], ["ladybug", 0.88]], "wet": [[0.3, 0.2, 2.8, "mud"], [0.58, -0.2, 2.8, "mud"]]},
	{"id": "backyard", "name": "Backyard Dash", "place": 5, "road": "dirt", "light": "day", "width": 13.5, "grip": 0.96,
		"beasts": [["ants", 0.18], ["dog", 0.44], ["beetle", 0.62], ["roller", 0.9, "ball"]], "wet": [[0.3, -0.2, 2.8, "mud"]]},
	{"id": "anthill", "name": "Ant Hill Trail", "place": 5, "road": "dirt", "light": "evening", "width": 13.5, "grip": 0.96,
		"beasts": [["ants", 0.14], ["beetle", 0.4], ["ants", 0.56], ["snail", 0.74], ["ants", 0.9]], "wet": [[0.66, 0.2, 2.8, "mud"]]},
	{"id": "getaway", "name": "Garden Getaway", "place": 5, "road": "dirt", "light": "day", "width": 13.5, "grip": 0.96, "open": true,
		"beasts": [["ants", 0.14], ["roller", 0.27, "ball"], ["beetle", 0.4], ["dog", 0.52], ["ants", 0.66], ["ladybug", 0.8]], "wet": [[0.33, 0.22, 2.8, "mud"], [0.6, -0.22, 2.8, "mud"]]},
	{"id": "backdoor", "name": "Back Door Dash", "place": 0, "road": "paper", "light": "morning", "width": 13.0, "grip": 1.0, "open": true,
		"beasts": [["roller", 0.15, "orange"], ["ants", 0.29], ["roach", 0.42], ["roller", 0.55, "tomato"], ["vacuum", 0.68], ["roach", 0.82]], "wet": [[0.35, -0.22, 2.6, "jam"], [0.62, 0.22, 2.4, "honey"]]},
	{"id": "hallway", "name": "Carpet Escape", "place": 1, "road": "wood", "light": "evening", "width": 13.0, "grip": 1.0, "open": true,
		"beasts": [["ladybug", 0.14], ["roller", 0.27, "marble"], ["spider", 0.42], ["vacuum", 0.56], ["roach", 0.68], ["roller", 0.82, "ball"]], "wet": []},
]

## The campaign: every room is a cup of its three courses (three rooms end with a Cat Chase), then the whole house. "ko": which races are a Knockout;
## "bonus": the course of the Coin Rush that closes it. Reach the top three of one to open the next.
const CUPS := [
	{"id": "kitchen", "name": "Kitchen Cup", "tracks": [0, 1, 2, 19], "bonus": 0, "top": 25.0, "skill": 0.86, "class": 0, "ko": []},
	{"id": "garden", "name": "Garden Cup", "tracks": [15, 16, 17, 18], "bonus": 15, "top": 26.5, "skill": 0.90, "class": 0, "ko": []},
	{"id": "living", "name": "Living Room Cup", "tracks": [3, 4, 5, 20], "bonus": 3, "top": 28.0, "skill": 0.93, "class": 1, "ko": [2]},
	{"id": "play", "name": "Playroom Cup", "tracks": [6, 7, 8], "bonus": 7, "top": 29.0, "skill": 0.95, "class": 1, "ko": []},
	{"id": "bath", "name": "Bathroom Cup", "tracks": [9, 10, 11], "bonus": 11, "top": 30.5, "skill": 0.96, "class": 1, "ko": [1]},
	{"id": "attic", "name": "Attic Cup", "tracks": [12, 13, 14], "bonus": 13, "top": 32.0, "skill": 0.98, "class": 2, "ko": [2]},
	{"id": "house", "name": "Whole House Cup", "tracks": [2, 17, 5, 8, 10, 14], "bonus": 16, "top": 33.5, "skill": 1.0, "class": 2, "ko": [3], "mirror": true},
]

static func count() -> int:
	return TRACKS.size()

## The round courses of a room.
static func courses_of(place: int) -> Array:
	return range(TRACKS.size()).filter(func(i): return int(TRACKS[i].place) == place and not is_open(i))

static func is_open(index: int) -> bool:
	return bool(TRACKS[index].get("open", false))

## The one-way courses.
static func chases() -> Array:
	return range(TRACKS.size()).filter(is_open)

## The course after this one of the same kind.
static func after(index: int) -> int:
	var i := (index + 1) % TRACKS.size()
	while is_open(i) != is_open(index):
		i = (i + 1) % TRACKS.size()
	return i

static func place_of(index: int) -> Dictionary:
	return PLACES[int(TRACKS[index].place)]

## The race-th race of a cup: {track, mirror, laps, ko}.
static func race_of(cup: int, race: int) -> Dictionary:
	var c: Dictionary = CUPS[cup]
	var ti := int(c.tracks[race])
	return {"track": ti, "mirror": bool(c.get("mirror", false)), "laps": 3, "ko": (c.ko as Array).has(race), "cat": is_open(ti)}

static func _cr(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	return 0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t)

static func build(index: int, mirror: bool = false) -> Dictionary:
	var flip := -1.0 if mirror else 1.0
	var def: Dictionary = TRACKS[index]
	var shape: Dictionary = Courses.SHAPES[def.id]
	var pts: Array = shape.pts
	var m := pts.size()
	var open := is_open(index)
	var dense := PackedVector2Array()
	var pt := func(i: int) -> Vector2:
		if open and i < 0:             # the ends of a one-way course go on straight
			return 2.0 * Vector2(pts[0][0], pts[0][1] * flip) - Vector2(pts[1][0], pts[1][1] * flip)
		if open and i >= m:
			return 2.0 * Vector2(pts[m - 1][0], pts[m - 1][1] * flip) - Vector2(pts[m - 2][0], pts[m - 2][1] * flip)
		return Vector2(pts[posmod(i, m)][0], pts[posmod(i, m)][1] * flip)
	for i in (m - 1 if open else m):
		var p: Array = []
		for k in [-1, 0, 1, 2]:
			p.append(pt.call(i + k))
		for j in 16:
			dense.append(_cr(p[0], p[1], p[2], p[3], j / 16.0))
	if open:
		dense.append(pt.call(m - 1))
	var total := 0.0
	var acc := PackedFloat32Array([0.0])
	for i in (dense.size() - 1 if open else dense.size()):
		total += dense[i].distance_to(dense[(i + 1) % dense.size()])
		acc.append(total)
	var n := int(round(total / STEP))
	var step := total / n
	var lead := LEAD if open else 0
	var pos := PackedVector3Array()
	var j := 0
	for i in n:
		var want := i * step
		while acc[j + 1] < want:
			j += 1
		var q := dense[j].lerp(dense[(j + 1) % dense.size()], (want - acc[j]) / maxf(acc[j + 1] - acc[j], 0.0001))
		pos.append(Vector3(q.x, _lift(fposmod(want - lead * step, total), total, shape.lifts), q.y))
	if open:
		pos = pos.slice(lead) + pos.slice(0, lead)
	var seam := n - 1 - lead if open else -1
	var dir := PackedVector2Array()
	var right := PackedVector2Array()
	var curv := PackedFloat32Array()
	for i in n:
		var a := pos[(i - 1 + n) % n] if not open or i != seam + 1 else pos[i]
		var b := pos[(i + 1) % n] if i != seam else pos[i]
		var d := Vector2(b.x - a.x, b.z - a.z).normalized()
		dir.append(d)
		right.append(Vector2(-d.y, d.x))
	for i in n:
		curv.append(dir[(i - 1 + n) % n].angle_to(dir[(i + 1) % n]) / (2.0 * step))
	var half: float = float(def.width) / 2.0
	if open:
		for k in range(-1, 3):
			curv[seam + k] = 0.0
	var t := {"n": n, "open": open, "seam": seam, "finish": seam - RUN if open else n, "pos": pos, "dir": dir, "right": right, "curv": curv, "step": step, "length": total, "index": index, "mirror": mirror,
		"half": half, "limit": half + SHOULDER, "laps": 1 if open else 3}
	for key in ["id", "name", "place", "road", "light", "width", "grip"]:
		t[key] = def[key]
	t["on"] = str(def.get("on", "floor"))
	# how far from the middle a car can go, and where it drops off instead
	var lims := PackedFloat32Array()
	var fall := PackedByteArray()
	for p in pos:
		fall.append(1 if p.y > RAISED else 0)
		lims.append(half + 0.4 + (SHOULDER - 0.4) * clampf(1.0 - p.y / RAISED, 0.0, 1.0))
	t["lims"] = lims
	t["fall"] = fall
	# jumps: a ramp of LIP samples up to the lip; behind some of them there is no road for "gap" samples
	t["jumps"] = []
	var hole := PackedByteArray()
	hole.resize(n)
	for q in shape.jumps:
		var lip := int(round(float(q[0]) * n))
		var gap := int(q[1]) / 2
		t.jumps.append({"i": lip, "gap": gap})
		for k in range(1, gap + 1):
			hole[posmod(lip + k, n)] = 1
	t["hole"] = hole
	var rise := PackedFloat32Array()    # what a jump's ramp adds to the road's height
	rise.resize(n)
	for q in t.jumps:
		for k in LIP + 1:
			rise[posmod(int(q.i) - LIP + k, n)] = LIP_H * k / float(LIP)
	t["rise"] = rise
	var boosts: Array = []
	for b in shape.pads:
		boosts.append({"i": int(float(b[0]) * n) % n, "d": float(b[1]) * float(def.width) * flip})
	t["boosts"] = boosts
	var mud: Array = []
	for z in def.wet:
		mud.append({"i": flat_spot(t, float(z[0]), 6), "d": float(z[1]) * float(def.width) * flip, "r": float(z[2]), "kind": str(z[3])})
	t["mud"] = mud
	t["checks"] = _checks(t)
	return t

## How high the road is lifted, s units after the start line.
static func _lift(s: float, total: float, lifts: Array) -> float:
	var y := 0.0
	for l in lifts:
		var into := s - float(l[0]) * total
		var left := float(l[1]) * total - s
		if into > 0.0 and left > 0.0:
			y += float(l[2]) * smoothstep(0.0, float(l[3]), into) * (smoothstep(0.0, float(l[4]), left) if float(l[4]) > 0.0 else 1.0)
	return y

## The sample nearest to a lap fraction where the road lies flat on the floor for `room` samples both ways, clear of the
## start, the jumps and where they land, and the pads.
static func flat_spot(t: Dictionary, frac: float, room: int, straight: float = 0.05) -> int:
	var n: int = t.n
	var want := int(frac * n)
	for relax in [1.0, 2.0, 99.0]:
		for off in range(0, n / 2):
			for s in [1, -1]:
				var i := posmod(want + off * s, n)
				if i < 14 or i > (n - 26 if not bool(t.open) else int(t.finish) - 12) or absf(float(t.curv[i])) > straight * relax:
					continue
				var ok := true
				for k in range(-room, room + 1):
					if t.pos[posmod(i + k, n)].y > 0.3:
						ok = false
						break
				for q in t.jumps:
					var a := i - int(q.i)
					ok = ok and not (a > -room - LIP - 3 and a < room + 20)
				for b in t.boosts:
					ok = ok and absi(i - int(b.i)) > 4 + room / 3
				if ok:
					return i
	return want

## Checkpoints of a lap as samples: every 330 units or so, on a straight, off the pads and jumps.
static func _checks(t: Dictionary) -> Array:
	var n: int = t.finish
	var many := clampi(int(round(float(t.length) / 330.0)) - 1, 2, 5)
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
			if t.pos[i].y > 0.4:
				s -= 12.0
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
	if absf(t.pos[a].y - t.pos[b].y) > 1.5:
		p.y = t.pos[a].y
	var ra := float(t.rise[a])
	var rb := float(t.rise[b])
	p.y += ra if rb < ra - 1.0 else lerpf(ra, rb, u)
	return Vector3(p.x + r.x * d, p.y, p.z + r.y * d)

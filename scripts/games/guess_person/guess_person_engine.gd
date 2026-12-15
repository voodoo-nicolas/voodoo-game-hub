extends RefCounted

## Guess the Person: you and the CPU each secretly pick one of 24 people. Take
## turns asking yes/no questions about looks ("Glasses?", "Red hair?"); every
## answer knocks down the faces it rules out. Name the other side's person to
## win; a wrong name loses. Own people and rules (2026-11-30). Pure logic.

const FEATURES := {
	"hair": ["black", "brown", "blond", "red", "grey", "bald"],
	"glasses": [true, false],
	"hat": [true, false],
	"beard": [true, false],
	"long": [true, false],
	"eyes": ["brown", "blue", "green"],
	"earrings": [true, false],
	"gender": ["man", "woman"],
	"tone": ["light", "medium", "dark"],
	"necklace": [true, false],
}
## The questions, as [feature, value, EN text]. Text is translated in the game.
const QUESTIONS := [
	["glasses", true, "Do they wear glasses?"],
	["hat", true, "Do they wear a hat?"],
	["beard", true, "Do they have a beard?"],
	["long", true, "Do they have long hair?"],
	["earrings", true, "Do they wear earrings?"],
	["hair", "black", "Is their hair black?"],
	["hair", "brown", "Is their hair brown?"],
	["hair", "blond", "Is their hair blond?"],
	["hair", "red", "Is their hair red?"],
	["hair", "grey", "Is their hair grey?"],
	["hair", "bald", "Are they bald?"],
	["eyes", "brown", "Are their eyes brown?"],
	["eyes", "blue", "Are their eyes blue?"],
	["eyes", "green", "Are their eyes green?"],
	# Skull mode ("Guess the Killer", was "Guess the Criminal") only, from KILLER_Q on:
	["weapon", "knife", "Do they carry a knife?"],
	["weapon", "bat", "Do they carry a bat?"],
	["weapon", "pistol", "Do they carry a pistol?"],
	["weapon", "crowbar", "Do they carry a crowbar?"],
	["scar", true, "Do they have a scar?"],
	["disguise", "mask", "Do they wear a mask?"],
	["disguise", "eyepatch", "Do they wear an eye patch?"],
	["disguise", "shades", "Do they wear sunglasses?"],
	["tattoo", true, "Do they have a face tattoo?"],
	# Classic again (owner 2026-12-05: gender and skin colour questions), appended so old saves keep their indexes:
	["gender", "man", "Is it a man?"],
	["gender", "woman", "Is it a woman?"],
	["tone", "light", "Is their skin light?"],
	["tone", "medium", "Is their skin medium?"],
	["tone", "dark", "Is their skin dark?"],
	# Skull mode again (owner 2026-12-09: "Guess the Killer", more weapons, delinquent looks), appended for old saves:
	["weapon", "axe", "Do they carry an axe?"],
	["weapon", "hammer", "Do they carry a hammer?"],
	["disguise", "hood", "Do they wear a hoodie?"],
	["neck_tat", true, "Do they have a neck tattoo?"],
	# Classic again (owner 2026-12-11: accessories group), appended for old saves:
	["necklace", true, "Do they wear a necklace?"],
]
const CLASSIC2_Q := 23  # questions from here on are Classic too
const KILLER2_Q := 28  # ...and from here on Skull mode only again
const CLASSIC3_Q := 32  # ...and the last one (necklace) is Classic again
const DISGUISES := ["none", "none", "mask", "eyepatch", "shades", "hood"]
const KILLER_Q := 14
const WEAPONS := ["knife", "bat", "pistol", "crowbar", "axe", "hammer"]
const NAMES := ["Ana", "Ben", "Carla", "Dev", "Elsa", "Femi", "Gus", "Hana", "Ivo", "Jade", "Kofi", "Lena",
	"Milo", "Nora", "Omar", "Pia", "Quin", "Rosa", "Sami", "Tara", "Umar", "Vera", "Wes", "Yuki"]
## Names now follow the drawn gender (owner 2026-12-05); NAMES above still sets the count (24).
const NAMES_W := ["Ana", "Carla", "Elsa", "Hana", "Jade", "Lena", "Nora", "Pia", "Rosa", "Tara", "Vera", "Yuki",
	"Mia", "Zoe", "Ines", "Lucia", "Amara", "Sofia", "Bea", "Iris", "Gala", "Noor", "Kim", "Olga"]
const NAMES_M := ["Ben", "Dev", "Femi", "Gus", "Ivo", "Kofi", "Milo", "Omar", "Quin", "Sami", "Umar", "Wes",
	"Leo", "Max", "Raul", "Tom", "Hugo", "Pablo", "Theo", "Abe", "Joel", "Nico", "Rami", "Yan"]
const SKINS := ["f6d2b8", "e8b48e", "c98e62", "9a6440", "6e4428", "f2c9a0"]
## Skin hexes per tone question (owner 2026-12-05).
const TONES := {"light": ["f6d2b8", "f2c9a0"], "medium": ["e8b48e", "c98e62"], "dark": ["9a6440", "6e4428"]}
## Shirt colours (owner 2026-12-05: different coloured shirts). Not a question.
## Hat colours and glasses shapes (owner 2026-12-09). Drawing only, not questions.
## Owner 2026-12-11: hats of many kinds and colours (no longer all blue fedoras), shirts by gender, face shapes, earring styles.
const HAT_COLS := ["c83a3a", "2f8a4a", "e8b02a", "6b4a2a", "222228", "7a7a84", "c8a060", "e8e4d8", "8a2a3a"]
const HATS_M := ["fedora", "cap", "beanie", "cowboy", "cap"]
const HATS_W := ["beret", "sun", "beanie", "fedora", "beret"]
const FACES_M := ["square", "square", "long", "oval", "round", "wide"]
const FACES_W := ["oval", "heart", "round", "heart", "long", "oval"]
const EAR_STYLES := ["stud", "hoop", "drop"]
const EAR_COLS := ["ffd23d", "d0d4dc", "e0605a"]
const SHIRTS_M := ["3d6fd8", "3da85a", "e8b02a", "2ab0b8", "5a5a66", "1e3a6a", "6b4a2a", "2f6a4a"]
const SHIRTS_W := ["d84a3d", "e8b02a", "8a4ad8", "e86aa8", "f08a2a", "5a5a66", "a02a4a", "f2f2f2"]
const GLASSES := ["square", "round", "cat", "aviator"]
const SHIRTS := ["3d6fd8", "d84a3d", "3da85a", "e8b02a", "8a4ad8", "2ab0b8", "e86aa8", "5a5a66", "f08a2a", "1e3a6a"]

var rng := RandomNumberGenerator.new()
var people: Array = []      # {"name", "hair", "glasses", "hat", "beard", "long", "eyes", "earrings", "skin"}
var my_secret := 0          # the player's person (the CPU must find it)
var cpu_secret := 0         # the CPU's person (the player must find it)
var my_up: Array = []       # bool per person: still standing on the player's board
var cpu_up: Array = []
var asked: Array = []       # question indexes the player has asked
var cpu_asked: Array = []
var level := 1              # 0 easy CPU (random questions), 1 normal (good), 2 hard (best)
var turn := "me"
var winner := ""
var killer := false         # skull mode: weapon + scar questions count too

func new_game(seed: int = 0, cpu_level: int = 1) -> void:
	rng.seed = seed if seed != 0 else randi()
	level = cpu_level
	_make_people()
	my_secret = rng.randi() % people.size()
	cpu_secret = rng.randi() % people.size()
	my_up = []
	cpu_up = []
	for i in people.size():
		my_up.append(true)
		cpu_up.append(true)
	asked = []
	cpu_asked = []
	turn = "me"
	winner = ""

## 24 different people: every question splits them (each feature is shared by several).
func _make_people() -> void:
	people = []
	var seen := {}
	var tries := 0
	while people.size() < NAMES.size() and tries < 5000:
		tries += 1
		var p := {}
		for f in FEATURES:
			var opts: Array = FEATURES[f]
			p[f] = opts[rng.randi() % opts.size()]
		if p.hair == "bald":
			p.long = false
		if p.gender == "woman":
			p.beard = false
			if p.hair == "bald" and rng.randf() < 0.85:  # few bald women, so the faces read at a glance
				continue
		elif p.long and rng.randf() < 0.8:  # few long-haired men, so men and women read apart (owner 2026-12-11)
			continue
		if p.hat and p.hair == "bald" and rng.randf() < 0.5:
			continue
		var key := str(p)
		if seen.has(key):
			continue
		seen[key] = true
		# Killer-mode extras, outside the key: Classic faces stay all different.
		p["weapon"] = WEAPONS[rng.randi() % WEAPONS.size()]
		p["scar"] = rng.randf() < 0.4
		p["tattoo"] = rng.randf() < 0.35
		p["disguise"] = DISGUISES[rng.randi() % DISGUISES.size()]
		var tones: Array = TONES[p.tone]
		p["skin"] = tones[rng.randi() % tones.size()]
		var wom: bool = p.gender == "woman"
		var shirts: Array = SHIRTS_W if wom else SHIRTS_M
		p["shirt"] = shirts[rng.randi() % shirts.size()]
		var faces: Array = FACES_W if wom else FACES_M
		p["face"] = faces[rng.randi() % faces.size()]
		var hats: Array = HATS_W if wom else HATS_M
		p["hat_t"] = hats[rng.randi() % hats.size()]
		p["ear_style"] = EAR_STYLES[rng.randi() % EAR_STYLES.size()]
		p["ear_c"] = EAR_COLS[rng.randi() % EAR_COLS.size()]
		p["ear_side"] = 1.0 if rng.randf() < 0.5 else -1.0  # men wear one earring, on this side
		p["style"] = rng.randi() % 3  # hair cut, drawing only
		p["hat_c"] = HAT_COLS[rng.randi() % HAT_COLS.size()]
		p["gshape"] = GLASSES[rng.randi() % GLASSES.size()]
		p["neck_tat"] = rng.randf() < 0.3
		var pool: Array = NAMES_W if p.gender == "woman" else NAMES_M
		var n_same := 0
		for q in people:
			if q.gender == p.gender:
				n_same += 1
		p["name"] = pool[n_same]
		people.append(p)

## The player picks who they are (the CPU must find this one).
func set_mine(i: int) -> void:
	my_secret = clampi(i, 0, people.size() - 1)

## Questions in play: Classic ones, plus the killer ones in skull mode.
func usable(q: int) -> bool:
	return killer or q < KILLER_Q or (q >= CLASSIC2_Q and q < KILLER2_Q) or q >= CLASSIC3_Q

func matches(person: int, q: int) -> bool:
	var qq: Array = QUESTIONS[q]
	return people[person][qq[0]] == qq[1]

## The player asks question q about the CPU's person: returns the answer and
## knocks down the faces that don't fit.
func ask(q: int) -> bool:
	var yes := matches(cpu_secret, q)
	for i in people.size():
		if my_up[i] and matches(i, q) != yes:
			my_up[i] = false
	asked.append(q)
	turn = "cpu"
	return yes

func left(board: Array) -> int:
	return board.count(true)

## The player names a person: right wins, wrong loses.
func guess(i: int) -> bool:
	winner = "me" if i == cpu_secret else "cpu"
	return winner == "me"

## The CPU's turn: guesses when it is sure, else asks. Returns
## {"kind": "ask", "q", "yes"} or {"kind": "guess", "who", "right"}.
func cpu_turn() -> Dictionary:
	var cands: Array = []
	for i in people.size():
		if cpu_up[i]:
			cands.append(i)
	if cands.size() == 1 or (level == 0 and cands.size() <= 2 and rng.randf() < 0.5):
		var who: int = cands[rng.randi() % cands.size()]
		winner = "cpu" if who == my_secret else "me"
		return {"kind": "guess", "who": who, "right": who == my_secret}
	var q := _cpu_question(cands)
	var yes := matches(my_secret, q)
	for i in cands:
		if matches(i, q) != yes:
			cpu_up[i] = false
	cpu_asked.append(q)
	turn = "me"
	return {"kind": "ask", "q": q, "yes": yes}

## Easy: any useful question. Normal: a good split, with some noise. Hard: the most even split.
func _cpu_question(cands: Array) -> int:
	var scored: Array = []
	for q in QUESTIONS.size():
		if cpu_asked.has(q) or not usable(q):
			continue
		var y := 0
		for i in cands:
			if matches(i, q):
				y += 1
		if y == 0 or y == cands.size():
			continue
		scored.append([absf(y - cands.size() / 2.0), q])
	if scored.is_empty():
		return 0
	scored.sort_custom(func(a, b): return a[0] < b[0])
	match level:
		0:
			return scored[rng.randi() % scored.size()][1]
		1:
			return scored[rng.randi() % mini(3, scored.size())][1]
	return scored[0][1]

func to_dict() -> Dictionary:
	return {"people": people, "my_secret": my_secret, "cpu_secret": cpu_secret, "my_up": my_up, "cpu_up": cpu_up,
		"asked": asked, "cpu_asked": cpu_asked, "level": level, "turn": turn}

func from_dict(d: Dictionary) -> void:
	people = d.people
	for p in people:  # saves from before the killer mode
		if not p.has("weapon"):
			p["weapon"] = "knife"
		if not p.has("scar"):
			p["scar"] = false
		if not p.has("tattoo"):
			p["tattoo"] = false
		if not p.has("disguise"):
			p["disguise"] = "none"
		if not p.has("gender"):
			p["gender"] = "man" if p.beard or p.hair == "bald" else "woman"
		if not p.has("tone"):
			p["tone"] = "light"
			for t in TONES:
				if (TONES[t] as Array).has(str(p.get("skin", ""))):
					p["tone"] = t
		if not p.has("shirt"):
			p["shirt"] = SHIRTS[str(p.name).hash() % SHIRTS.size()]
		if not p.has("hat_c"):
			p["hat_c"] = "3d5a8a"
		if not p.has("gshape"):
			p["gshape"] = "square"
		if not p.has("neck_tat"):
			p["neck_tat"] = false
		var is_w: bool = p.gender == "woman"
		var pal: Array = SHIRTS_W if is_w else SHIRTS_M
		if not pal.has(str(p.shirt)):
			p["shirt"] = pal[str(p.name).hash() % pal.size()]
		if not p.has("face"):
			var fl: Array = FACES_W if is_w else FACES_M
			p["face"] = fl[str(p.name).hash() % fl.size()]
		if not p.has("hat_t"):
			var hl: Array = HATS_W if is_w else HATS_M
			p["hat_t"] = hl[str(p.name).hash() % hl.size()]
		if HAT_COLS.find(str(p.hat_c)) < 0:
			p["hat_c"] = HAT_COLS[str(p.name).hash() % HAT_COLS.size()]
		if not p.has("ear_style"):
			p["ear_style"] = EAR_STYLES[str(p.name).hash() % 3]
			p["ear_c"] = EAR_COLS[str(p.name).hash() % 3]
			p["ear_side"] = 1.0 if str(p.name).hash() % 2 == 0 else -1.0
		if not p.has("necklace"):
			p["necklace"] = false
		if not p.has("style"):
			p["style"] = str(p.name).hash() % 3
	my_secret = int(d.my_secret)
	cpu_secret = int(d.cpu_secret)
	my_up = d.my_up
	cpu_up = d.cpu_up
	asked = d.asked.map(func(v): return int(v))
	cpu_asked = d.cpu_asked.map(func(v): return int(v))
	level = int(d.level)
	turn = str(d.turn)
	winner = ""

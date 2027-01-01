extends RefCounted

## TechWars: what lasts between fights. XP earned, what it was spent on, stars, records, feats. No nodes: headless-testable.
## The purse is worked out (earned + badges - paid), so the copies of two devices merge without anything being paid twice.
## XP here is this game's own play money: never sold, never bought. badges: achievement id -> the XP it said it gives.
## paid keys: "w:<weapon>", "p:<paint>", "m:<module>", "u:<upgrade>:<step>". stars: Data.key(mission) -> bits (1 done, 2 armor, 4 time).
## Also "f:<frame>" and "d:<drone>". crates: Data.key(mission) -> 1, the yellow crates found; the marks of the chips are counted
## from them. A frame with "won" belongs to whoever has won that mission. build / chips / drone / trim: what the suit wears.
## A feat (Data.FEATS) is never written down: it is done when its number is reached, and what it gives is yours from then on.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const PATH := "user://techwars_progress.json"
const COUNTS := ["earned", "best", "wave", "kills", "parts", "cars", "air", "clean", "blooms", "felled", "squashed", "wasps", "night", "net_wins", "net_kills", "net_games"]

var data := {}
var mem_only := false           # tests: never write the save file

func _init() -> void:
	reload()

func reload() -> void:
	var d = SaveUtil.read(PATH)
	data = clean(d if d is Dictionary else {})

func save() -> void:
	if not mem_only:
		SaveUtil.write(PATH, data)

static func _num(d: Dictionary, k: String) -> int:
	var v = d.get(k, 0)
	return maxi(0, int(v)) if v is float or v is int else 0

static func price(key: String) -> int:
	var p := key.split(":")
	match p[0]:
		"w":
			for w in Data.WEAPONS:
				if w.id == p[1]:
					return int(w.price)
		"p":
			for w in Data.PAINTS:
				if w.id == p[1]:
					return int(w.price)
		"f":
			return int(Data.frame(p[1]).get("price", 0))
		"d":
			for w in Data.DRONES:
				if w.id == p[1]:
					return int(w.price)
		"m":
			return int(Data.module(p[1]).get("price", 0))
		"u":
			for u in Data.UPGRADES:
				if u.id == p[1] and p.size() > 2 and int(p[2]) >= 1 and int(p[2]) <= Data.STEP_PRICES.size():
					return Data.STEP_PRICES[int(p[2]) - 1]
	return 0

static func clean(d: Dictionary) -> Dictionary:
	var out := {"v": 1, "level": clampi(_num(d, "level") if d.has("level") else 1, 0, 2),
		"arm_r": str(d.get("arm_r", "autocannon")), "arm_l": str(d.get("arm_l", "missiles")), "paint": str(d.get("paint", "rust")), "trim": str(d.get("trim", "")), "mod": str(d.get("mod", "")), "drone": str(d.get("drone", "scout")), "build": Data.START_BUILD.duplicate(), "chips": [], "crates": {}, "paid": {}, "stars": {}, "badges": {}}
	for k in COUNTS:
		out[k] = _num(d, k)
	if d.get("badges") is Dictionary:
		for k in d.badges:
			out.badges[str(k)] = mini(_num(d.badges, k), 200)
	if d.get("paid") is Dictionary:
		for k in d.paid:
			var full := price(str(k))
			if full > 0:
				out.paid[str(k)] = full
	var keys := range(Data.MISSIONS.size()).map(func(i): return Data.key(i))
	if d.get("crates") is Dictionary:
		for k in d.crates:
			if str(k) in keys:
				out.crates[str(k)] = 1
	if d.get("stars") is Dictionary:
		for k in d.stars:
			if str(k) in keys:
				out.stars[str(k)] = _num(d.stars, k) & 7
	for side in ["r", "l"]:
		var w := Data.weapon(out["arm_" + side])
		if w.id != out["arm_" + side] or not _owned(out, "w", w):
			out["arm_" + side] = "autocannon" if side == "r" else "missiles"
	if Data.paint(out.paint).id != out.paint or not _owned(out, "p", Data.paint(out.paint)):
		out.paint = "rust"
	if out.trim != "" and (Data.paint(out.trim).id != out.trim or not _owned(out, "p", Data.paint(out.trim))):
		out.trim = ""
	if Data.drone(out.drone).id != out.drone or not _owned(out, "d", Data.drone(out.drone)):
		out.drone = "scout"
	if d.get("build") is Dictionary:
		for s in Data.SLOTS:
			var f := Data.frame(str(d.build.get(s, "")))
			if not f.is_empty() and f.slot == s and _owned(out, "f", f):
				out.build[s] = f.id
	if d.get("chips") is Array:
		for c in d.chips:
			if out.chips.size() < Data.CHIP_SLOTS and not (str(c) in out.chips) and mark_in(out, str(c)) > 0:
				out.chips.append(str(c))
	if out.mod != "" and (Data.module(out.mod).is_empty() or not _owned(out, "m", Data.module(out.mod))):
		out.mod = ""
	return out

## d = progress data, thing = an entry of the lists.
static func _owned(d: Dictionary, kind: String, thing: Dictionary) -> bool:
	if thing.has("feat"):
		return feat_done(d, str(thing.feat))
	if thing.has("won"):
		return _bits(d, int(thing.won)) > 0
	return int(thing.price) == 0 or d.paid.has(kind + ":" + str(thing.id))

## The mark of a chip: how many of its crates were found (0 = none yet).
static func mark_in(d: Dictionary, id: String) -> int:
	var n := 0
	for i in Data.MISSIONS.size():
		if Data.chip_of(i).id == id and d.crates.has(Data.key(i)):
			n += 1
	return n

func mark(id: String) -> int:
	return mark_in(data, id)

func has_crate(i: int) -> bool:
	return data.crates.has(Data.key(i))

## The yellow crate of mission i: true the first time.
func found_crate(i: int) -> bool:
	if i < 0 or has_crate(i):
		return false
	data.crates[Data.key(i)] = 1
	var id: String = Data.chip_of(i).id
	if data.chips.size() < Data.CHIP_SLOTS and not (id in data.chips):      # a free place: fitted at once
		data.chips.append(id)
	save()
	return true

## Puts a chip in, or takes it out; false when all places are taken.
func toggle_chip(id: String) -> bool:
	if id in data.chips:
		data.chips.erase(id)
	elif mark(id) > 0 and data.chips.size() < Data.CHIP_SLOTS:
		data.chips.append(id)
	else:
		return false
	save()
	return true

# ---------- feats ----------

static func _bits(d: Dictionary, i: int) -> int:
	var b := int(d.stars.get(Data.key(i), 0))
	return (b & 1) + ((b >> 1) & 1) + ((b >> 2) & 1)

## How far a feat is: the number it counts.
static func feat_count(d: Dictionary, id: String) -> int:
	var f := Data.feat(id)
	match str(f.get("stat", "")):
		"":
			return 0
		"stars":
			var n := 0
			for i in Data.MISSIONS.size():
				n += _bits(d, i)
			return n
		"bosses":
			var n := 0
			for i in Data.MISSIONS.size():
				n += 1 if Data.is_boss(i) and _bits(d, i) > 0 else 0
			return n
	return int(d.get(f.stat, 0))

static func feat_done(d: Dictionary, id: String) -> bool:
	var f := Data.feat(id)
	return not f.is_empty() and feat_count(d, id) >= int(f.goal)

func done_feats() -> Array:
	return Data.FEATS.filter(func(f): return feat_done(data, f.id)).map(func(f): return f.id)

## Counts one fight in (names of COUNTS).
func count(list: Dictionary) -> void:
	for k in list:
		data[k] = int(data[k]) + int(list[k])

## The XP an achievement promises goes into the purse, once.
func badge(id: String, xp: int) -> void:
	if not data.badges.has(id):
		data.badges[id] = xp
		save()

# ---------- the purse ----------

func xp() -> int:
	var n := int(data.earned)
	for k in data.badges:
		n += int(data.badges[k])
	for k in data.paid:
		n -= int(data.paid[k])
	return maxi(0, n)

func has_weapon(id: String) -> bool:
	return _owned(data, "w", Data.weapon(id))

func has_paint(id: String) -> bool:
	return _owned(data, "p", Data.paint(id))

func has_module(id: String) -> bool:
	return not Data.module(id).is_empty() and _owned(data, "m", Data.module(id))

func has(kind: String, id: String) -> bool:
	if kind == "f":
		return not Data.frame(id).is_empty() and _owned(data, "f", Data.frame(id))
	if kind == "d":
		return Data.drone(id).id == id and _owned(data, "d", Data.drone(id))
	return has_weapon(id) if kind == "w" else (has_paint(id) if kind == "p" else (has_module(id) if kind == "m" else false))

## Steps bought (0-5).
func step_of(id: String) -> int:
	var n := 0
	while data.paid.has("u:%s:%d" % [id, n + 1]):
		n += 1
	return n

func kit() -> Dictionary:
	var k := {}
	for u in Data.UPGRADES:
		k[u.id] = steps(u.id)
	k["mod"] = str(data.mod)
	k["build"] = data.build.duplicate()
	k["drone"] = str(data.drone)
	var c := {}
	for id in data.chips:
		c[Data.chip(id).stat] = float(Data.chip(id).by) * mark(id)
	k["chips"] = c
	return k

## Steps that count: the bought ones and the prototype of the feat.
func steps(id: String) -> int:
	var n := step_of(id)
	for u in Data.UPGRADES:
		if u.id == id and u.has("feat") and feat_done(data, str(u.feat)):
			n += 1
	return n

func _key(kind: String, id: String) -> String:
	return "u:%s:%d" % [id, step_of(id) + 1] if kind == "u" else kind + ":" + id

## What it costs now; 0 = nothing left to buy.
func cost(kind: String, id: String) -> int:
	var k := _key(kind, id)
	return 0 if data.paid.has(k) else price(k)

func buy(kind: String, id: String) -> bool:
	var c := cost(kind, id)
	if c <= 0 or xp() < c:
		return false
	data.paid[_key(kind, id)] = c
	if kind != "u":
		wear(kind, id)
	save()
	return true

## side: which arm a weapon goes on ("" = the one it is made for).
func wear(kind: String, id: String, side: String = "") -> void:
	if kind == "w" and has_weapon(id):
		data["arm_" + (side if side in ["r", "l"] else str(Data.weapon(id).side))] = id
	elif kind == "f" and has("f", id):
		data.build[Data.frame(id).slot] = id
	elif kind == "d" and has("d", id):
		data.drone = id
	elif kind == "t" and (id == "" or has_paint(id)):
		data.trim = id
	elif kind == "p" and has_paint(id):
		data.paint = id
	elif kind == "m" and has_module(id):
		data.mod = id
	save()

## A step for the suit is within reach.
func can_step() -> bool:
	return Data.UPGRADES.any(func(u): return cost("u", u.id) > 0 and xp() >= cost("u", u.id))

func can_afford_any() -> bool:
	var s := xp()
	for w in Data.WEAPONS:
		if int(w.price) > 0 and not has_weapon(w.id) and s >= int(w.price):
			return true
	for f in Data.FRAMES:
		if int(f.price) > 0 and not has("f", f.id) and s >= int(f.price):
			return true
	for m in Data.DRONES:
		if int(m.price) > 0 and not has("d", m.id) and s >= int(m.price):
			return true
	for m in Data.MODULES:
		if int(m.price) > 0 and not has_module(m.id) and s >= int(m.price):
			return true
	for u in Data.UPGRADES:
		var c := cost("u", u.id)
		if c > 0 and s >= c:
			return true
	return false

# ---------- missions ----------

func stars(i: int) -> int:
	return _bits(data, i)

func star_total() -> int:
	var n := 0
	for i in Data.MISSIONS.size():
		n += stars(i)
	return n

func done_total() -> int:
	var n := 0
	for i in Data.MISSIONS.size():
		n += 1 if stars(i) > 0 else 0
	return n

## How many missions can be played: everything up to the last one you have won, and the next. (Not up to the first gap:
## whoever played when a place had ten missions keeps every place that was open.)
func open_missions() -> int:
	for i in range(Data.MISSIONS.size() - 1, -1, -1):
		if stars(i) > 0:
			return mini(Data.MISSIONS.size(), i + 2)
	return 1

## The mission to play next: the first one not won yet (the last one when all are).
func next_mission() -> int:
	for i in Data.MISSIONS.size():
		if stars(i) == 0:
			return i
	return Data.MISSIONS.size() - 1

## Zones open in Survival: where you have won a mission (Rust City always).
func open_zones() -> int:
	return mini(Data.ZONES.size(), (open_missions() - 1) / Data.PER_PLACE + 1)

## Writes a won mission down; returns the XP it paid. more = 1.25 with the Salvager.
func finished(i: int, level: int, got: Array, score: int, found: int, more: float = 1.0) -> int:
	var was := stars(i)
	var bits := int(data.stars.get(Data.key(i), 0))
	for k in 3:
		if got[k]:
			bits |= 1 << k
	data.stars[Data.key(i)] = bits
	if level == 2 and got[1]:
		data.clean = int(data.clean) + 1
	var pay := int(((found + 50 + i * 3) * [0.8, 1.0, 1.4][level] + 30 * (stars(i) - was)) * more)
	data.earned = int(data.earned) + pay
	data.best = maxi(int(data.best), score)
	save()
	return pay

## A lost mission, a Survival run or an online battle still pays for what you shot loose.
func earn(found: int, score: int, wave: int = 0) -> int:
	data.earned = int(data.earned) + found
	data.best = maxi(int(data.best), score)
	data.wave = maxi(int(data.wave), wave)
	save()
	return found

# ---------- cloud (scripts/common/cloud_save.gd) ----------

static func score(d: Dictionary) -> int:
	return _num(d, "earned") + _num(d, "net_kills")

static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var x := clean(a)
	var y := clean(b)
	for k in COUNTS:
		x[k] = maxi(int(x[k]), int(y[k]))
	for k in y.paid:
		x.paid[k] = y.paid[k]
	for k in y.stars:
		x.stars[k] = int(x.stars.get(k, 0)) | int(y.stars[k])
	for k in y.crates:
		x.crates[k] = 1
	for k in y.badges:
		x.badges[k] = maxi(int(x.badges.get(k, 0)), int(y.badges[k]))
	if a.is_empty():
		for k in ["arm_r", "arm_l", "paint", "trim", "mod", "level", "drone", "build", "chips"]:
			x[k] = y[k]
	return x

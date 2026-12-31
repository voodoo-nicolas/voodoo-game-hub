extends RefCounted

## The Hunt: what lasts between hunts. Points earned, what they were spent on, the hunter's book, the goals.
## No nodes: headless-testable. The purse is worked out (earned - paid - fines), so the copies of two devices merge
## without anything being paid twice. Points are play money: never sold, never bought.
## paid keys: "rg:<region>", "rf:<rifle>", "g:<gear>:<step>".
## book: animal -> {n: taken, far: longest shot, heart / lungs / brain: how often}. seen: animals ever named in the scope.
## did: "<region>:<goal>" -> how far that goal is; done goals pay GOAL_POINTS once ("gp" list).

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const PATH := "user://sniper_hold_hunter.json"      # (sniper_hold_progress.json holds the old game's contract stars: left alone)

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

static func price(key: String) -> int:
	var p := key.split(":")
	match p[0]:
		"rg":
			for r in Data.REGIONS:
				if r.id == p[1]:
					return int(r.price)
		"rf":
			for r in Data.RIFLES:
				if r.id == p[1]:
					return int(r.price)
		"g":
			for g in Data.GEAR:
				if g.id == p[1] and p.size() > 2 and int(p[2]) >= 1 and int(p[2]) <= g.prices.size():
					return int(g.prices[int(p[2]) - 1])
	return 0

static func _num(d: Dictionary, k: String) -> int:
	var v = d.get(k, 0)
	return maxi(0, int(v)) if v is float or v is int else 0

static func clean(d: Dictionary) -> Dictionary:
	var out := {"v": 1, "earned": _num(d, "earned"), "fines": _num(d, "fines"), "hunts": _num(d, "hunts"), "best": _num(d, "best"), "far": _num(d, "far"),
		"region": str(d.get("region", "north_america")), "rifle": str(d.get("rifle", "r22")), "paid": {}, "book": {}, "seen": {}, "did": {}, "gp": []}
	if d.get("paid") is Dictionary:
		for k in d.paid:
			var full := price(str(k))
			if full > 0:
				out.paid[str(k)] = full
	if d.get("book") is Dictionary:
		for id in d.book:
			if Data.ANIMALS.has(id) and d.book[id] is Dictionary:
				var b := {}
				for k in ["n", "far", "heart", "lungs", "brain"]:
					b[k] = _num(d.book[id], k)
				out.book[id] = b
	if d.get("seen") is Dictionary:
		for id in d.seen:
			if Data.ANIMALS.has(id):
				out.seen[id] = true
	if d.get("did") is Dictionary:
		for k in d.did:
			if _goal(str(k)).size() > 0:
				out.did[str(k)] = _num(d.did, k)
	if d.get("gp") is Array:
		for k in d.gp:
			if _goal(str(k)).size() > 0 and not out.gp.has(str(k)):
				out.gp.append(str(k))
	if Data.REGIONS[Data.region_index(out.region)].id != out.region or not (Data.REGIONS[Data.region_index(out.region)].price == 0 or out.paid.has("rg:" + out.region)):
		out.region = "north_america"
	if Data.find(Data.RIFLES, out.rifle).id != out.rifle or not (Data.find(Data.RIFLES, out.rifle).price == 0 or out.paid.has("rf:" + out.rifle)):
		out.rifle = "r22"
	return out

static func _goal(key: String) -> Dictionary:
	var p := key.split(":")
	if p.size() == 2 and Data.GOALS.has(p[0]) and p[1].is_valid_int() and int(p[1]) >= 0 and int(p[1]) < Data.GOALS[p[0]].size():
		return Data.GOALS[p[0]][int(p[1])]
	return {}

# ---------- the purse ----------

func points() -> int:
	var t := int(data.fines)
	for k in data.paid:
		t += int(data.paid[k])
	return maxi(0, int(data.earned) - t)

func has_region(id: String) -> bool:
	return Data.REGIONS[Data.region_index(id)].price == 0 or data.paid.has("rg:" + id)

func has_rifle(id: String) -> bool:
	return Data.find(Data.RIFLES, id).price == 0 or data.paid.has("rf:" + id)

func rifles() -> Array:
	return Data.RIFLES.filter(func(r): return has_rifle(r.id)).map(func(r): return r.id)

func best_power() -> int:
	return Data.RIFLES.reduce(func(a, r): return maxi(a, int(r.power)) if has_rifle(r.id) else a, 1)

func gear(id: String) -> int:
	var n := 0
	while data.paid.has("g:%s:%d" % [id, n + 1]):
		n += 1
	return n

func kit() -> Dictionary:
	var k := {}
	for g in Data.GEAR:
		k[g.id] = gear(g.id)
	return k

func _key(kind: String, id: String) -> String:
	return "g:%s:%d" % [id, gear(id) + 1] if kind == "g" else kind + ":" + id

## What it costs now; 0 = nothing left to buy.
func cost(kind: String, id: String) -> int:
	var k := _key(kind, id)
	return 0 if data.paid.has(k) else price(k)

func buy(kind: String, id: String) -> bool:
	var c := cost(kind, id)
	if c <= 0 or points() < c:
		return false
	data.paid[_key(kind, id)] = c
	if kind == "rf":
		data.rifle = id
	elif kind == "rg":
		data.region = id
	save()
	return true

func can_afford_any() -> bool:
	for r in Data.RIFLES:
		if not has_rifle(r.id) and points() >= int(r.price):
			return true
	for g in Data.GEAR:
		var c := cost("g", g.id)
		if c > 0 and points() >= c:
			return true
	return false

func choose_rifle(id: String) -> void:
	if has_rifle(id):
		data.rifle = id
		save()

func choose_region(id: String) -> void:
	if has_region(id):
		data.region = id
		save()

# ---------- the book and the goals ----------

func taken(id: String) -> int:
	return int(data.book.get(id, {}).get("n", 0))

func known() -> Dictionary:
	var k := {}
	for id in data.book:
		if taken(id) > 0:
			k[id] = true
	return k

func kinds(region: String) -> int:
	return Data.REGIONS[Data.region_index(region)].animals.filter(func(a): return taken(a) > 0).size()

func goal_need(region: String, i: int) -> int:
	var g: Dictionary = Data.GOALS[region][i]
	match g.k:
		"all":
			return Data.REGIONS[Data.region_index(region)].animals.size()
		"far":
			return 1
	return int(g.n)

func goal_now(region: String, i: int) -> int:
	if Data.GOALS[region][i].k == "all":
		return kinds(region)
	return mini(int(data.did.get("%s:%d" % [region, i], 0)), goal_need(region, i))

func goal_done(region: String, i: int) -> bool:
	return data.gp.has("%s:%d" % [region, i])

func goals_done(region: String) -> int:
	var n := 0
	for i in Data.GOALS[region].size():
		n += 1 if goal_done(region, i) else 0
	return n

func saw(id: String) -> bool:
	if data.seen.has(id):
		return false
	data.seen[id] = true
	return true

## Writes one hunt down. bag = the engine's cards. Returns {"goals": [indices reached now], "goal_pts": n, "best": bool, "fresh": [animals]}.
func hunted(region: String, bag: Array, pts: int, fine: int) -> Dictionary:
	var out := {"goals": [], "goal_pts": 0, "best": false, "fresh": []}
	data.hunts = int(data.hunts) + 1
	data.earned = int(data.earned) + maxi(pts + fine, 0)         # pts already has the fine taken off
	data.fines = mini(int(data.fines) + fine, int(data.earned))
	if pts > int(data.best):
		data.best = pts
		out.best = true
	for c in bag:
		var b: Dictionary = data.book.get(c.id, {"n": 0, "far": 0, "heart": 0, "lungs": 0, "brain": 0})
		if int(b.n) == 0:
			out.fresh.append(c.id)
		b.n = int(b.n) + 1
		b.far = maxi(int(b.far), int(c.d))
		if b.has(c.organ):
			b[c.organ] = int(b[c.organ]) + 1
		data.book[c.id] = b
		data.seen[c.id] = true
		data.far = maxi(int(data.far), int(c.d))
		for i in Data.GOALS[region].size():
			var g: Dictionary = Data.GOALS[region][i]
			var yes := false
			match g.k:
				"take":
					yes = g.a == c.id
				"organ":
					yes = g.o == c.organ
				"far":
					yes = float(c.d) >= float(g.m)
				"calm":
					yes = bool(c.calm)
			if yes:
				var k := "%s:%d" % [region, i]
				data.did[k] = int(data.did.get(k, 0)) + 1
	for i in Data.GOALS[region].size():
		if not goal_done(region, i) and goal_now(region, i) >= goal_need(region, i):
			data.gp.append("%s:%d" % [region, i])
			data.earned = int(data.earned) + int(Data.GOAL_POINTS[i])
			out.goals.append(i)
			out.goal_pts += int(Data.GOAL_POINTS[i])
	save()
	return out

# ---------- cloud (scripts/common/cloud_save.gd) ----------

static func score(d: Dictionary) -> int:
	return _num(d, "earned")

static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var x := clean(a)
	var y := clean(b)
	for k in ["earned", "fines", "hunts", "best", "far"]:
		x[k] = maxi(int(x[k]), int(y[k]))
	for k in y.paid:
		x.paid[k] = y.paid[k]
	for id in y.book:
		var m: Dictionary = x.book.get(id, {})
		for k in y.book[id]:
			m[k] = maxi(int(m.get(k, 0)), int(y.book[id][k]))
		x.book[id] = m
	x.seen.merge(y.seen)
	for k in y.did:
		x.did[k] = maxi(int(x.did.get(k, 0)), int(y.did[k]))
	for k in y.gp:
		if not x.gp.has(k):
			x.gp.append(k)
	if a.is_empty():
		x.region = y.region
		x.rifle = y.rifle
	return x

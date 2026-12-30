extends RefCounted

## TechWars: what lasts between fights. Scrap earned, what it was spent on, stars, records. No nodes: headless-testable.
## The purse is worked out (earned - paid), so the copies of two devices merge without anything being paid twice.
## Scrap is play money: never sold, never bought.
## paid keys: "w:<weapon>", "p:<paint>", "u:<upgrade>:<step>". stars: mission index -> bits (1 done, 2 armor, 4 time).

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const PATH := "user://techwars_progress.json"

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
		"u":
			for u in Data.UPGRADES:
				if u.id == p[1] and p.size() > 2 and int(p[2]) >= 1 and int(p[2]) <= Data.STEP_PRICES.size():
					return Data.STEP_PRICES[int(p[2]) - 1]
	return 0

static func clean(d: Dictionary) -> Dictionary:
	var out := {"v": 1, "earned": _num(d, "earned"), "best": _num(d, "best"), "wave": _num(d, "wave"), "kills": _num(d, "kills"), "level": clampi(_num(d, "level") if d.has("level") else 1, 0, 2),
		"arm_r": str(d.get("arm_r", "autocannon")), "arm_l": str(d.get("arm_l", "missiles")), "paint": str(d.get("paint", "rust")), "paid": {}, "stars": {}}
	if d.get("paid") is Dictionary:
		for k in d.paid:
			var full := price(str(k))
			if full > 0:
				out.paid[str(k)] = full
	if d.get("stars") is Dictionary:
		for k in d.stars:
			if str(k).is_valid_int() and int(str(k)) >= 0 and int(str(k)) < Data.MISSIONS.size():
				out.stars[str(k)] = _num(d.stars, k) & 7
	for side in ["r", "l"]:
		var w := Data.weapon(out["arm_" + side])
		if w.id != out["arm_" + side] or w.side != side or not (w.price == 0 or out.paid.has("w:" + w.id)):
			out["arm_" + side] = "autocannon" if side == "r" else "missiles"
	if Data.paint(out.paint).id != out.paint or not (Data.paint(out.paint).price == 0 or out.paid.has("p:" + out.paint)):
		out.paint = "rust"
	return out

# ---------- the purse ----------

func scrap() -> int:
	var n := int(data.earned)
	for k in data.paid:
		n -= int(data.paid[k])
	return maxi(0, n)

func has_weapon(id: String) -> bool:
	return Data.weapon(id).price == 0 or data.paid.has("w:" + id)

func has_paint(id: String) -> bool:
	return Data.paint(id).price == 0 or data.paid.has("p:" + id)

func step_of(id: String) -> int:
	var n := 0
	while data.paid.has("u:%s:%d" % [id, n + 1]):
		n += 1
	return n

func kit() -> Dictionary:
	var k := {}
	for u in Data.UPGRADES:
		k[u.id] = step_of(u.id)
	return k

func _key(kind: String, id: String) -> String:
	return "u:%s:%d" % [id, step_of(id) + 1] if kind == "u" else kind + ":" + id

## What it costs now; 0 = nothing left to buy.
func cost(kind: String, id: String) -> int:
	var k := _key(kind, id)
	return 0 if data.paid.has(k) else price(k)

func buy(kind: String, id: String) -> bool:
	var c := cost(kind, id)
	if c <= 0 or scrap() < c:
		return false
	data.paid[_key(kind, id)] = c
	if kind != "u":
		wear(kind, id)
	save()
	return true

func wear(kind: String, id: String) -> void:
	if kind == "w" and has_weapon(id):
		data["arm_" + Data.weapon(id).side] = id
	elif kind == "p" and has_paint(id):
		data.paint = id
	save()

func can_afford_any() -> bool:
	var s := scrap()
	for w in Data.WEAPONS:
		if not has_weapon(w.id) and s >= int(w.price):
			return true
	for u in Data.UPGRADES:
		var c := cost("u", u.id)
		if c > 0 and s >= c:
			return true
	return false

# ---------- missions ----------

func stars(i: int) -> int:
	var b := int(data.stars.get(str(i), 0))
	return (b & 1) + ((b >> 1) & 1) + ((b >> 2) & 1)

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

## How many missions can be played: every finished one and the next.
func open_missions() -> int:
	for i in Data.MISSIONS.size():
		if stars(i) == 0:
			return i + 1
	return Data.MISSIONS.size()

## Zones open in Survival: where you have won a mission (Rust City always).
func open_zones() -> int:
	return mini(Data.ZONES.size(), (open_missions() - 1) / 4 + 1)

## Writes a won mission down; returns the scrap it paid.
func finished(i: int, level: int, got: Array, score: int, found: int) -> int:
	var was := stars(i)
	var bits := int(data.stars.get(str(i), 0))
	for k in 3:
		if got[k]:
			bits |= 1 << k
	data.stars[str(i)] = bits
	var pay := int((found + 60 + i * 12) * [0.8, 1.0, 1.4][level]) + 40 * (stars(i) - was)
	data.earned = int(data.earned) + pay
	data.best = maxi(int(data.best), score)
	save()
	return pay

## A lost mission or a Survival run still pays for the scrap you shot loose.
func earn(found: int, score: int, wave: int = 0) -> int:
	data.earned = int(data.earned) + found
	data.best = maxi(int(data.best), score)
	data.wave = maxi(int(data.wave), wave)
	save()
	return found

# ---------- cloud (scripts/common/cloud_save.gd) ----------

static func score(d: Dictionary) -> int:
	return _num(d, "earned")

static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var x := clean(a)
	var y := clean(b)
	for k in ["earned", "best", "wave", "kills"]:
		x[k] = maxi(int(x[k]), int(y[k]))
	for k in y.paid:
		x.paid[k] = y.paid[k]
	for k in y.stars:
		x.stars[k] = int(x.stars.get(k, 0)) | int(y.stars[k])
	if a.is_empty():
		for k in ["arm_r", "arm_l", "paint", "level"]:
			x[k] = y[k]
	return x

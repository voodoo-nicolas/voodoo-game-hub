extends RefCounted

## Sniper Shot: what lasts between duels. Coins earned, what was bought (and for how much), the Ladder,
## the daily crate. No nodes: headless-testable.
## The purse is worked out (earned - paid), so the copies of two devices merge without paying twice.
## paid keys: "w:<woman>", "r:<rifle>", "g:<gear>:<level>". Coins are play money, never sold.
## Hub subscribers: every woman is free to wear (looks only), rifles and gear cost a quarter less in coins.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Data = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")
const PATH := "user://sniper_shot_progress.json"
const SUB_PRICE := 0.75
const CRATE_COINS := 75          # the free crate, once a day, always the same

var data := {}
var sub_check := Callable()      # "is this player a subscriber right now?" (HomeKit.full_access)

func _init() -> void:
	reload()

func reload() -> void:
	var d = SaveUtil.read(PATH)
	data = clean(d if d is Dictionary else {})

func save() -> void:
	SaveUtil.write(PATH, data)

static func _price(key: String) -> int:
	var p := key.split(":")
	match p[0]:
		"w":
			for w in Data.WOMEN:
				if w.id == p[1]:
					return int(w.price)
		"r":
			for r in Data.RIFLES:
				if r.id == p[1]:
					return int(r.price)
		"g":
			for g in Data.GEAR:
				if g.id == p[1] and p.size() > 2 and int(p[2]) >= 1 and int(p[2]) <= g.prices.size():
					return int(g.prices[int(p[2]) - 1])
	return 0

static func clean(d: Dictionary) -> Dictionary:
	var out := {"v": 1, "earned": maxi(0, int(d.get("earned", 0))), "paid": {}, "beaten": clampi(int(d.get("beaten", 0)), 0, Data.RIVALS.size()),
		"day": str(d.get("day", "")), "woman": str(d.get("woman", "vega")), "rifle": str(d.get("rifle", "driftwood"))}
	var p = d.get("paid", {})
	if p is Dictionary:
		for k in p:
			var full := _price(str(k))
			if full > 0:
				out.paid[str(k)] = clampi(int(p[k]), int(full * SUB_PRICE), full)
	if Data.find(Data.WOMEN, out.woman).id != out.woman:
		out.woman = "vega"
	if Data.find(Data.RIFLES, out.rifle).id != out.rifle:
		out.rifle = "driftwood"
	return out

func is_sub() -> bool:
	return sub_check.is_valid() and bool(sub_check.call())

func coins() -> int:
	var t := 0
	for k in data.paid:
		t += int(data.paid[k])
	return maxi(0, int(data.earned) - t)

func earn(n: int) -> void:
	data.earned = int(data.earned) + maxi(0, n)
	save()

func has_woman(id: String) -> bool:
	return int(Data.find(Data.WOMEN, id).price) == 0 or data.paid.has("w:" + id) or is_sub()

func has_rifle(id: String) -> bool:
	return int(Data.find(Data.RIFLES, id).price) == 0 or data.paid.has("r:" + id)

func gear(id: String) -> int:
	var n := 0
	while data.paid.has("g:%s:%d" % [id, n + 1]):
		n += 1
	return n

## What the next step costs this player now; 0 = nothing left to buy.
func cost(kind: String, id: String) -> int:
	var key := ""
	match kind:
		"w":
			key = "w:" + id
		"r":
			key = "r:" + id
		"g":
			key = "g:%s:%d" % [id, gear(id) + 1]
	if data.paid.has(key):
		return 0
	var full := _price(key)
	return int(round(full * SUB_PRICE)) if kind != "w" and is_sub() else full

func buy(kind: String, id: String) -> bool:
	var c := cost(kind, id)
	if c <= 0 or coins() < c:
		return false
	data.paid[("g:%s:%d" % [id, gear(id) + 1]) if kind == "g" else kind + ":" + id] = c
	if kind == "w":
		data.woman = id
	elif kind == "r":
		data.rifle = id
	save()
	return true

## Who and what she takes to a duel (a look whose subscription ended goes back to the first one).
func woman() -> Dictionary:
	return Data.find(Data.WOMEN, str(data.woman) if has_woman(str(data.woman)) else "vega")

func rifle() -> Dictionary:
	return Data.find(Data.RIFLES, str(data.rifle) if has_rifle(str(data.rifle)) else "driftwood")

func choose(kind: String, id: String) -> void:
	if kind == "w" and has_woman(id):
		data.woman = id
	elif kind == "r" and has_rifle(id):
		data.rifle = id
	save()

func gear_bonus(id: String) -> float:
	return float(Data.find(Data.GEAR, id).add) * gear(id)

func crate_ready(today: String) -> bool:
	return str(data.day) < today

func open_crate(today: String) -> int:
	if not crate_ready(today):
		return 0
	data.day = today
	earn(CRATE_COINS)
	return CRATE_COINS

func can_afford_any() -> bool:
	for w in Data.WOMEN:
		if not has_woman(w.id) and coins() >= cost("w", w.id):
			return true
	for r in Data.RIFLES:
		if not has_rifle(r.id) and coins() >= cost("r", r.id):
			return true
	for g in Data.GEAR:
		var c := cost("g", g.id)
		if c > 0 and coins() >= c:
			return true
	return false

# ---------- cloud (scripts/common/cloud_save.gd) ----------

static func score(d: Dictionary) -> int:
	return int(d.get("earned", 0)) * 100 + int(d.get("beaten", 0))

static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var x := clean(a)
	var y := clean(b)
	for k in y.paid:
		x.paid[k] = mini(int(x.paid.get(k, y.paid[k])), int(y.paid[k]))
	x.earned = maxi(int(x.earned), int(y.earned))
	x.beaten = maxi(int(x.beaten), int(y.beaten))
	x.day = maxi_str(str(x.day), str(y.day))
	if a.is_empty():
		x.woman = y.woman
		x.rifle = y.rifle
	return x

static func maxi_str(a: String, b: String) -> String:
	return a if a > b else b

extends RefCounted

## Sniper Shot: what lasts between duels. Coins earned, what was bought (and for how much), the Ladder,
## the daily crate. No nodes: headless-testable.
## The purse is worked out (earned - paid), so the copies of two devices merge without paying twice.
## paid keys: "w:<woman>", "r:<rifle>", "g:<gear>:<level>", "o:<outfit>". Coins are play money, never sold.
## won: outfits that came out of the free crate. crate: coins the crate has given (part of earned).
## Hub subscribers: every woman and outfit is free to wear (looks only), rifles and gear cost a quarter less in coins.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Data = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")
const PATH := "user://sniper_shot_progress.json"
const SUB_PRICE := 0.75

var data := {}
var mem_only := false           # tests: never write the save file
var sub_check := Callable()      # "is this player a subscriber right now?" (HomeKit.full_access)

func _init() -> void:
	reload()

func reload() -> void:
	var d = SaveUtil.read(PATH)
	data = clean(d if d is Dictionary else {})

func save() -> void:
	if not mem_only:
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
		"o":
			for o in Data.OUTFITS:
				if o.id == p[1]:
					return int(o.price)
	return 0

static func _is_outfit(id: String) -> bool:
	for o in Data.OUTFITS:
		if o.id == id:
			return true
	return false

static func clean(d: Dictionary) -> Dictionary:
	var out := {"v": 1, "earned": maxi(0, int(d.get("earned", 0))), "paid": {}, "beaten": clampi(int(d.get("beaten", 0)), 0, Data.RIVALS.size()),
		"day": str(d.get("day", "")), "woman": str(d.get("woman", "vega")), "rifle": str(d.get("rifle", "driftwood")),
		"outfit": str(d.get("outfit", "")), "won": []}
	var won = d.get("won", [])
	if won is Array:
		for o in won:
			if _is_outfit(str(o)) and not out.won.has(str(o)):
				out.won.append(str(o))
	if not _is_outfit(out.outfit):
		out.outfit = ""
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

## Hers for good (bought or won), whatever happens to a subscription.
func owns_outfit(id: String) -> bool:
	return data.paid.has("o:" + id) or data.won.has(id)

## "" = her own clothes.
func has_outfit(id: String) -> bool:
	return id == "" or (_is_outfit(id) and (owns_outfit(id) or is_sub()))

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
		"o":
			key = "o:" + id
			if has_outfit(id):
				return 0
	if data.paid.has(key):
		return 0
	var full := _price(key)
	return int(round(full * SUB_PRICE)) if kind in ["r", "g"] and is_sub() else full

func buy(kind: String, id: String) -> bool:
	var c := cost(kind, id)
	if c <= 0 or coins() < c:
		return false
	data.paid[("g:%s:%d" % [id, gear(id) + 1]) if kind == "g" else kind + ":" + id] = c
	if kind == "w":
		data.woman = id
	elif kind == "r":
		data.rifle = id
	elif kind == "o":
		data.outfit = id
	save()
	return true

## Who and what she takes to a duel (a look whose subscription ended goes back to the first one).
func woman() -> Dictionary:
	return Data.find(Data.WOMEN, str(data.woman) if has_woman(str(data.woman)) else "vega")

func rifle() -> Dictionary:
	return Data.find(Data.RIFLES, str(data.rifle) if has_rifle(str(data.rifle)) else "driftwood")

## The outfit she has on: "" = her own clothes (also when a subscription that lent it has ended).
func outfit() -> String:
	return str(data.outfit) if has_outfit(str(data.outfit)) else ""

func kit() -> Dictionary:
	var k := {}
	for g in Data.GEAR:
		k[g.id] = gear(g.id)
	return k

## How she looks in a duel: the woman, plus the outfit and gear that show on her and on her rifle.
## with_kit false: an online duel, where gear is off.
func look(with_kit: bool = true) -> Dictionary:
	return dressed(woman(), outfit(), kit() if with_kit else {})

static func dressed(w: Dictionary, p_outfit: String, p_kit: Dictionary = {}) -> Dictionary:
	var l := w.duplicate()
	l["outfit"] = p_outfit if _is_outfit(p_outfit) else ""
	l["kit"] = p_kit
	return l

func choose(kind: String, id: String) -> void:
	if kind == "w" and has_woman(id):
		data.woman = id
	elif kind == "r" and has_rifle(id):
		data.rifle = id
	elif kind == "o" and has_outfit(id):
		data.outfit = id
	save()

func gear_bonus(id: String) -> float:
	return float(Data.find(Data.GEAR, id).add) * gear(id)

func crate_ready(today: String) -> bool:
	return str(data.day) < today

## Opens today's crate. roll: 0..1, pick: 0..1 (which outfit). Returns {} (not ready), {"coins": n} or
## {"outfit": id}. The chances are Data.CRATE; an outfit is one she does not own yet.
func open_crate(today: String, roll: float, pick: float = 0.0) -> Dictionary:
	if not crate_ready(today):
		return {}
	data.day = today
	var at := clampf(roll, 0.0, 0.999999) * 100.0
	for c in Data.CRATE:
		at -= float(c.w)
		if at >= 0.0:
			continue
		if c.has("coins"):
			earn(int(c.coins))
			return {"coins": int(c.coins)}
		var free := []
		for o in Data.OUTFITS:
			if not owns_outfit(o.id):
				free.append(o.id)
		if free.is_empty():
			earn(Data.CRATE_SPARE)
			return {"coins": Data.CRATE_SPARE}
		var id: String = free[mini(free.size() - 1, int(clampf(pick, 0.0, 1.0) * free.size()))]
		data.won.append(id)
		save()
		return {"outfit": id}
	earn(int(Data.CRATE[0].coins))
	return {"coins": int(Data.CRATE[0].coins)}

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
	for o in Data.OUTFITS:
		if not has_outfit(o.id) and coins() >= cost("o", o.id):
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
	for o in y.won:
		if not x.won.has(o):
			x.won.append(o)
	if a.is_empty():
		x.woman = y.woman
		x.rifle = y.rifle
		x.outfit = y.outfit
	return x

static func maxi_str(a: String, b: String) -> String:
	return a if a > b else b

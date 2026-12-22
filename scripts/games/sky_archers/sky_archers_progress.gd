extends RefCounted

## Archery Clash 2D: what lasts between runs (owner 2026-12-22: "theres no long term power up, gearing up,
## skills, nothing. theres no levels"). Stars per campaign level, coins earned, gear bought, difficulty.
## The purse is worked out (earned - spent on gear), so the device and account copies can be merged key by
## key (merge) without paying anything twice. No Nodes: headless-testable.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Eng = preload("res://scripts/games/sky_archers/sky_archers_engine.gd")
const PATH := "user://sky_archers_progress.json"
const GEAR_PRICE := [600, 1400, 2800, 5000, 8000]   # to level 1..5, the same for each line
const STAR_COINS := 150                              # each star the first time
const ARMOR_NAMES := ["Leather", "Bronze", "Iron", "Steel", "Gold", "Dragon"]

var data := {}

func _init() -> void:
	reload()

func reload() -> void:
	var d = SaveUtil.read(PATH)
	data = clean(d if d is Dictionary else {})

static func clean(d: Dictionary) -> Dictionary:
	var out := {"v": 1, "stars": {}, "earned": maxi(0, int(d.get("earned", 0))), "gear": {}, "diff": clampi(int(d.get("diff", 1)), 0, 2)}
	var st = d.get("stars", {})
	if st is Dictionary:
		for k in st:
			var n := int(str(k))
			if n >= 1 and n <= Eng.LEVELS.size() and int(st[k]) > 0:
				out.stars[str(n)] = clampi(int(st[k]), 1, 3)
	var g = d.get("gear", {})
	for id in Eng.GEAR:
		out.gear[id] = clampi(int(g.get(id, 0)) if g is Dictionary else 0, 0, Eng.GEAR_MAX)
	return out

func save() -> void:
	SaveUtil.write(PATH, data)

func stars(n: int) -> int:
	return int(data.stars.get(str(n), 0))

func total_stars() -> int:
	return score(data) % 1000

func cleared() -> int:
	return data.stars.size()

## The furthest level open: the one after the last cleared in a row.
func furthest() -> int:
	var n := 1
	while n < Eng.LEVELS.size() and stars(n) > 0:
		n += 1
	return n

func is_open(n: int) -> bool:
	return n <= furthest()

func gear(id: String) -> int:
	return int(data.gear.get(id, 0))

func spent() -> int:
	var t := 0
	for id in Eng.GEAR:
		for i in gear(id):
			t += int(GEAR_PRICE[i])
	return t

func coins() -> int:
	return maxi(0, int(data.earned) - spent())

func earn(n: int) -> void:
	if n > 0:
		data.earned = int(data.earned) + n

## Price of the next level of a gear line; 0 = already at the top.
func price(id: String) -> int:
	return int(GEAR_PRICE[gear(id)]) if gear(id) < Eng.GEAR_MAX else 0

func can_buy(id: String) -> bool:
	return price(id) > 0 and coins() >= price(id)

func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	data.gear[id] = gear(id) + 1
	save()
	return true

func any_affordable() -> bool:
	for id in Eng.GEAR:
		if can_buy(id):
			return true
	return false

## A won level: keeps the best stars, pays for new ones. Returns the coins paid.
func win_level(n: int, s: int) -> int:
	var old := stars(n)
	if s > old:
		data.stars[str(n)] = s
	var pay := maxi(0, s - old) * STAR_COINS
	earn(pay)
	return pay

func owned_arrows() -> Array:
	var out := []
	for need in Eng.UNLOCK_LEVEL:
		out.append(int(need) == 0 or stars(int(need)) > 0)
	return out

## Give an engine this player's gear (before reset / from_dict).
func equip(engine) -> void:
	for id in Eng.GEAR:
		engine.gear[id] = gear(id)
	engine.owned = owned_arrows()

# ---------- cloud (scripts/common/cloud_save.gd) ----------

static func score(d: Dictionary) -> int:
	var t := 0
	for k in d.get("stars", {}):
		t += int(d.stars[k])
	return int(d.get("earned", 0)) * 1000 + t

## Best of both copies, key by key.
static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var x := clean(a)
	var y := clean(b)
	for k in y.stars:
		x.stars[k] = maxi(int(x.stars.get(k, 0)), int(y.stars[k]))
	for id in Eng.GEAR:
		x.gear[id] = maxi(int(x.gear[id]), int(y.gear[id]))
	x.earned = maxi(int(x.earned), int(y.earned))
	if a.is_empty():
		x.diff = y.diff
	return x

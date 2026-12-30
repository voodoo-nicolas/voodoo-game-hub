extends RefCounted

## Moon Lander RELOADED: the hangar's goods. Four landers and six upgrades, all bought with
## credits earned by flying (never with money); paints are looks only. Numbers only: the
## models are in moon_lander_models.gd, the money rules in the game (subscriber 25% off gear,
## paints free: game-tier-perks).

## thrust / turn / fuel / legs = times the normal; hull in points.
const SHIPS := {
	"pioneer": {"name": "Pioneer", "price": 0, "thrust": 1.0, "turn": 1.0, "fuel": 1.0, "legs": 1.0, "hull": 100},
	"wasp": {"name": "Wasp", "price": 400, "thrust": 1.12, "turn": 1.4, "fuel": 0.85, "legs": 0.95, "hull": 75},
	"ox": {"name": "Ox", "price": 700, "thrust": 0.96, "turn": 0.85, "fuel": 1.3, "legs": 1.25, "hull": 160},
	"comet": {"name": "Comet", "price": 1200, "thrust": 1.3, "turn": 1.2, "fuel": 1.0, "legs": 0.95, "hull": 95},
}
const ORDER := ["pioneer", "wasp", "ox", "comet"]

const MAX_RANK := 5
## step = what one rank adds; price = rank 1, each next rank costs that much more.
const UPGRADES := {
	"tank": {"name": "Fuel tank", "step": 0.08, "price": 60},
	"engine": {"name": "Engine", "step": 0.05, "price": 80},
	"legs": {"name": "Landing legs", "step": 0.08, "price": 60},
	"hull": {"name": "Hull", "step": 14.0, "price": 60},
	"magnet": {"name": "Magnet", "step": 9.0, "price": 50},
	"battery": {"name": "Battery", "step": 1.0, "price": 150, "max": 2},
}
const UP_ORDER := ["tank", "engine", "legs", "hull", "magnet", "battery"]

## [name, Classic outline, foil, cabin, price]. 0 credits = free; -1 = subscribers only (the two from 2026-12-24).
const PAINTS := [
	["Classic", Color("29e6ff"), Color("e0a93a"), Color("d9dde8"), 0],
	["Ruby", Color("ff5a6e"), Color("c23a48"), Color("f3dde0"), -1],
	["Violet", Color("b98cff"), Color("7a4bd0"), Color("e8def8"), -1],
	["Mint", Color("5affc0"), Color("2fae8a"), Color("e2f6ee"), 150],
	["Sunset", Color("ff9a4a"), Color("d9622b"), Color("ffe6cc"), 150],
	["Night", Color("7f9cff"), Color("2b3f86"), Color("8791a8"), 250],
	["Rescue", Color("ff4a3a"), Color("d8d8dc"), Color("e2452f"), 250],
]

static func rank_max(id: String) -> int:
	return int(UPGRADES[id].get("max", MAX_RANK))

static func rank_price(id: String, rank: int) -> int:
	return int(UPGRADES[id].price) * (rank + 1)

static func stats(ship: String, up: Dictionary) -> Dictionary:
	var s: Dictionary = SHIPS.get(ship, SHIPS.pioneer)
	return {
		"thrust": float(s.thrust) + float(up.get("engine", 0)) * 0.05,
		"turn": float(s.turn),
		"fuel": float(s.fuel) * (1.0 + float(up.get("tank", 0)) * 0.08),
		"legs": float(s.legs) * (1.0 + float(up.get("legs", 0)) * 0.08),
		"hull": float(s.hull) + float(up.get("hull", 0)) * 14.0,
		"magnet": float(up.get("magnet", 0)) * 9.0,
		"charges": 1 + int(up.get("battery", 0)),
	}

extends RefCounted

## TechWars: the lists. Weapons, upgrades, paints, robots, zones, missions. No logic, no nodes.
## Append to lists, never reorder ZONES / MISSIONS: progress is kept by mission index.

## Shown on the Garage screen and the loading screen: raise it with every build that is handed out.
const VERSION := "v1 try 1"

## side r = right arm (gun), l = left arm (heavy). kind: slug, rail, plasma, missile, flame, beam, shell.
## dmg a hit, gap = seconds between shots, heat a shot (flame and beam: a second), spread in radians,
## speed 0 = hits at once, blast = radius of the explosion.
const WEAPONS := [
	{"id": "autocannon", "side": "r", "name": "Autocannon", "what": "Fast and steady. Never lets you down.", "kind": "slug", "dmg": 10.0, "gap": 0.115, "heat": 2.6, "spread": 0.010, "speed": 210.0, "n": 1, "blast": 0.0, "reach": 170.0, "price": 0},
	{"id": "scatter", "side": "r", "name": "Scattergun", "what": "Tears off arms up close.", "kind": "slug", "dmg": 11.0, "gap": 0.72, "heat": 13.0, "spread": 0.055, "speed": 190.0, "n": 9, "blast": 0.0, "reach": 60.0, "price": 450},
	{"id": "railgun", "side": "r", "name": "Railgun", "what": "One shot, straight through.", "kind": "rail", "dmg": 120.0, "gap": 1.35, "heat": 27.0, "spread": 0.0, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 260.0, "price": 1000},
	{"id": "plasma", "side": "r", "name": "Plasma Thrower", "what": "Slow fireballs that burst.", "kind": "plasma", "dmg": 36.0, "gap": 0.34, "heat": 8.5, "spread": 0.012, "speed": 85.0, "n": 1, "blast": 3.4, "reach": 150.0, "price": 1700},
	{"id": "missiles", "side": "l", "name": "Missile Pod", "what": "Four missiles that find their way.", "kind": "missile", "dmg": 26.0, "gap": 3.0, "heat": 17.0, "spread": 0.10, "speed": 46.0, "n": 4, "blast": 4.0, "reach": 190.0, "price": 0},
	{"id": "flamer", "side": "l", "name": "Flamethrower", "what": "Melts whatever comes near.", "kind": "flame", "dmg": 95.0, "gap": 0.0, "heat": 22.0, "spread": 0.20, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 19.0, "price": 400},
	{"id": "beam", "side": "l", "name": "Cutter Beam", "what": "Cuts limbs off, one by one.", "kind": "beam", "dmg": 70.0, "gap": 0.0, "heat": 24.0, "spread": 0.0, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 140.0, "price": 900},
	{"id": "mortar", "side": "l", "name": "Siege Mortar", "what": "A heavy shell in a high arc.", "kind": "shell", "dmg": 130.0, "gap": 2.3, "heat": 21.0, "spread": 0.0, "speed": 52.0, "n": 1, "blast": 9.0, "reach": 150.0, "price": 1400},
]

## Five steps each.
const UPGRADES := [
	{"id": "plate", "name": "Armor Plates", "what": "+20 armor a step"},
	{"id": "shield", "name": "Shield Coil", "what": "+15 shield a step, and it comes back sooner"},
	{"id": "cool", "name": "Cooling", "what": "Weapons cool 14% faster a step"},
	{"id": "jets", "name": "Jets", "what": "More dashes and longer jumps"},
	{"id": "optics", "name": "Targeting", "what": "+6% damage to robot parts a step"},
]
const STEP_PRICES := [150, 300, 550, 900, 1400]

const PAINTS := [
	{"id": "rust", "name": "Rust Red", "col": "a63d22", "trim": "2e2c2a", "price": 0},
	{"id": "sand", "name": "Desert Sand", "col": "b89257", "trim": "3a3228", "price": 100},
	{"id": "steel", "name": "Bare Steel", "col": "7d868c", "trim": "24282c", "price": 100},
	{"id": "moss", "name": "Moss Green", "col": "55683a", "trim": "23261c", "price": 200},
	{"id": "cobalt", "name": "Cobalt", "col": "2a559c", "trim": "1c2230", "price": 300},
	{"id": "hazard", "name": "Hazard Yellow", "col": "d99a12", "trim": "1d1b18", "price": 400},
	{"id": "ghost", "name": "Ghost White", "col": "cfd2cf", "trim": "33373b", "price": 600},
	{"id": "night", "name": "Night Black", "col": "26282c", "trim": "b8232a", "price": 800},
]

## Hit shapes: part -> [centre at size 1, radius, share of the hit points, how much of a hit reaches the core].
## A robot looks along -z. "core" never comes off; when its hit points are gone the robot falls.
const BODIES := {
	"biped": {
		"core": [Vector3(0, 2.75, 0), 0.92, 0.0, 1.0],
		"head": [Vector3(0, 3.95, -0.12), 0.46, 0.28, 1.8],
		"arm_r": [Vector3(1.3, 2.5, -0.3), 0.55, 0.34, 0.55],
		"arm_l": [Vector3(-1.3, 2.5, -0.3), 0.55, 0.34, 0.55],
		"leg_r": [Vector3(0.52, 1.0, 0), 0.62, 0.42, 0.55],
		"leg_l": [Vector3(-0.52, 1.0, 0), 0.62, 0.42, 0.55]},
	"crab": {
		"core": [Vector3(0, 1.25, 0.1), 0.92, 0.0, 1.0],
		"head": [Vector3(0, 1.35, -0.95), 0.40, 0.30, 1.8],
		"leg_r": [Vector3(1.35, 0.8, 0), 0.62, 0.40, 0.5],
		"leg_l": [Vector3(-1.35, 0.8, 0), 0.62, 0.40, 0.5]},
	"drone": {
		"core": [Vector3(0, 0, 0), 0.85, 0.0, 1.0],
		"head": [Vector3(0, -0.1, -0.7), 0.36, 0.5, 1.8]},
	"turret": {
		"core": [Vector3(0, 1.2, 0), 1.0, 0.0, 0.8],
		"head": [Vector3(0, 2.4, -0.1), 0.75, 0.6, 1.4]},
	"core": {
		"core": [Vector3(0, 2.2, 0), 1.7, 0.0, 1.0]},
	"beacon": {
		"core": [Vector3(0, 2.5, 0), 1.6, 0.0, 1.0]},
}

## near / far = the distance it likes to keep. gun = its attack. pay = points (a third of that in scrap).
const ROBOTS := {
	"skitter": {"name": "Skitter", "body": "crab", "size": 0.85, "hp": 46.0, "speed": 11.0, "turn": 5.0, "near": 0.0, "far": 4.0, "gun": "bite", "dmg": 9.0, "gap": 1.1, "pay": 40, "col": "94602a"},
	"grunt": {"name": "Rifleman", "body": "biped", "size": 1.0, "hp": 95.0, "speed": 5.6, "turn": 2.6, "near": 16.0, "far": 42.0, "gun": "burst", "dmg": 6.0, "gap": 2.3, "pay": 60, "col": "647040"},
	"drone": {"name": "Buzzard", "body": "drone", "size": 1.0, "hp": 38.0, "speed": 10.0, "turn": 4.0, "near": 10.0, "far": 30.0, "gun": "burst", "dmg": 4.0, "gap": 1.9, "pay": 50, "col": "9a8a34"},
	"lancer": {"name": "Lancer", "body": "biped", "size": 1.12, "hp": 85.0, "speed": 5.0, "turn": 2.2, "near": 40.0, "far": 85.0, "gun": "lance", "dmg": 26.0, "gap": 4.2, "pay": 90, "col": "b8a878"},
	"warden": {"name": "Warden", "body": "biped", "size": 1.08, "hp": 130.0, "speed": 5.0, "turn": 1.7, "near": 5.0, "far": 14.0, "gun": "scatter", "dmg": 5.0, "gap": 2.4, "pay": 110, "col": "33608a", "shield": 170.0},
	"brute": {"name": "Brute", "body": "biped", "size": 1.5, "hp": 330.0, "speed": 4.0, "turn": 1.4, "near": 14.0, "far": 50.0, "gun": "missiles", "dmg": 11.0, "gap": 4.6, "pay": 200, "col": "99501c", "reactor": true},
	"turret": {"name": "Sentry Gun", "body": "turret", "size": 1.1, "hp": 120.0, "speed": 0.0, "turn": 1.8, "near": 0.0, "far": 75.0, "gun": "burst", "dmg": 6.0, "gap": 2.0, "pay": 60, "col": "74694a"},
	"core": {"name": "Reactor", "body": "core", "size": 1.0, "hp": 240.0, "speed": 0.0, "turn": 0.0, "near": 0.0, "far": 0.0, "gun": "", "dmg": 0.0, "gap": 9.0, "pay": 120, "col": "4a4e52"},
	"beacon": {"name": "Beacon", "body": "beacon", "size": 1.0, "hp": 850.0, "speed": 0.0, "turn": 0.0, "near": 0.0, "far": 0.0, "gun": "", "dmg": 0.0, "gap": 9.0, "pay": 0, "col": "8c9298"},
	"ace": {"name": "Red Ace", "body": "biped", "size": 1.15, "hp": 1000.0, "speed": 9.0, "turn": 3.4, "near": 14.0, "far": 44.0, "gun": "ace", "dmg": 8.0, "gap": 1.9, "pay": 500, "col": "9c1f22", "boss": true, "acts": ["burst", "dash", "lance", "burst", "missiles", "dash"]},
	"king": {"name": "Rust King", "body": "biped", "size": 2.5, "hp": 1700.0, "speed": 4.6, "turn": 1.2, "near": 10.0, "far": 36.0, "gun": "boss", "dmg": 11.0, "gap": 2.6, "pay": 900, "col": "a8421a", "reactor": true, "boss": true, "acts": ["burst", "stomp", "missiles", "charge"], "call": {"grunt": 2}},
	"claw": {"name": "Harbor Claw", "body": "crab", "size": 3.0, "hp": 2300.0, "speed": 6.0, "turn": 1.5, "near": 8.0, "far": 34.0, "gun": "boss", "dmg": 11.0, "gap": 2.4, "pay": 1100, "col": "2a7a6c", "boss": true, "acts": ["burst", "charge", "stomp", "burst"], "call": {"skitter": 4}},
	"furnace": {"name": "The Furnace", "body": "biped", "size": 2.7, "hp": 2200.0, "speed": 4.0, "turn": 1.2, "near": 9.0, "far": 30.0, "gun": "boss", "dmg": 10.0, "gap": 2.4, "pay": 1300, "col": "3a3230", "reactor": true, "boss": true, "acts": ["flame", "missiles", "stomp", "flame", "charge"], "call": {"drone": 4}},
	"widow": {"name": "White Widow", "body": "crab", "size": 3.2, "hp": 3800.0, "speed": 7.0, "turn": 1.6, "near": 16.0, "far": 60.0, "gun": "boss", "dmg": 13.0, "gap": 2.2, "pay": 1500, "col": "b8c4cc", "boss": true, "acts": ["lance", "burst", "charge", "lance", "stomp"], "call": {"skitter": 4, "lancer": 1}},
	"foreman": {"name": "The Foreman", "body": "biped", "size": 3.4, "hp": 5800.0, "speed": 4.6, "turn": 1.2, "near": 12.0, "far": 55.0, "gun": "boss", "dmg": 14.0, "gap": 2.0, "pay": 2500, "col": "20242c", "reactor": true, "boss": true, "acts": ["missiles", "lance", "stomp", "burst", "flame", "charge"], "call": {"warden": 1, "drone": 3}},
}

const ZONES := [
	{"id": "rust", "name": "Rust City", "where": "The first city that fell"},
	{"id": "harbor", "name": "Toxic Harbor", "where": "Green water, dead ships"},
	{"id": "ash", "name": "Ash Refinery", "where": "It has burned for forty years"},
	{"id": "ice", "name": "Frozen Line", "where": "Where the last army stopped"},
	{"id": "foundry", "name": "The Foundry", "where": "It still builds them"},
]

## type: clear (every wave), hold (keep the Beacon alive for `secs`), cores (blow up the Reactors), hunt / boss (that robot).
## waves: what comes, one after the other; hold and cores send them round again. par = seconds for the time star.
const MISSIONS := [
	{"z": 0, "type": "clear", "name": "First Steps", "waves": [{"skitter": 3}, {"grunt": 2}, {"grunt": 2, "skitter": 3}], "par": 110,
		"brief": "Pilot, your suit is awake. The machines own this city. Take back one street."},
	{"z": 0, "type": "hold", "name": "The Signal", "secs": 80, "waves": [{"skitter": 3}, {"grunt": 2}, {"drone": 3}, {"grunt": 2, "skitter": 2}], "par": 0,
		"brief": "Our Beacon calls survivors home. They heard it too. Keep it standing."},
	{"z": 0, "type": "cores", "name": "Lights Out", "cores": 3, "waves": [{"turret": 3, "grunt": 2}, {"skitter": 4}, {"grunt": 2, "drone": 2}], "par": 150,
		"brief": "Three Reactors feed this district. Blow them up and the streets go dark."},
	{"z": 0, "type": "boss", "name": "Rust King", "boss": "king", "waves": [{"king": 1}], "par": 150,
		"brief": "It was a crane once. Now it rules. The Reactor on its back is its weak spot."},
	{"z": 1, "type": "clear", "name": "Dead Ships", "waves": [{"drone": 4}, {"grunt": 3, "skitter": 3}, {"lancer": 1, "grunt": 2}, {"brute": 1, "drone": 3}], "par": 170,
		"brief": "Lancers ahead. When you see the red line, dash."},
	{"z": 1, "type": "cores", "name": "Pump Station", "cores": 4, "waves": [{"turret": 4, "lancer": 1}, {"skitter": 5}, {"grunt": 3}], "par": 170,
		"brief": "They pump poison into the last clean bay. Four Reactors. No mercy."},
	{"z": 1, "type": "hunt", "name": "The Red Ace", "boss": "ace", "waves": [{"ace": 1, "drone": 2}], "par": 100,
		"brief": "One of them learned to fight like a pilot. It has been waiting for you."},
	{"z": 1, "type": "boss", "name": "Harbor Claw", "boss": "claw", "waves": [{"claw": 1}], "par": 170,
		"brief": "Something big walks on the sea floor. Jump when it stamps."},
	{"z": 2, "type": "clear", "name": "Burning Ground", "waves": [{"skitter": 6}, {"warden": 1, "grunt": 2}, {"warden": 2, "drone": 3}, {"brute": 1, "warden": 1, "lancer": 1}], "par": 190,
		"brief": "Wardens carry a shield. Get round them, or break it."},
	{"z": 2, "type": "hold", "name": "Last Convoy", "secs": 100, "waves": [{"grunt": 3}, {"skitter": 5}, {"brute": 1, "drone": 2}, {"warden": 1, "lancer": 1}], "par": 0,
		"brief": "Four hundred people are crossing behind you. Give them a hundred seconds."},
	{"z": 2, "type": "cores", "name": "Fuel Lines", "cores": 5, "waves": [{"turret": 5, "warden": 1}, {"drone": 5}, {"grunt": 3, "lancer": 1}], "par": 200,
		"brief": "The whole refinery is one big bomb. Light it."},
	{"z": 2, "type": "boss", "name": "The Furnace", "boss": "furnace", "waves": [{"furnace": 1}], "par": 190,
		"brief": "It burns everything near it. Keep moving, keep your distance."},
	{"z": 3, "type": "clear", "name": "White Silence", "waves": [{"lancer": 3}, {"skitter": 7}, {"brute": 2}, {"warden": 2, "lancer": 2}], "par": 200,
		"brief": "The last army froze right here. Their machines did not."},
	{"z": 3, "type": "hunt", "name": "Twin Aces", "boss": "ace", "waves": [{"ace": 2}], "par": 150,
		"brief": "The Ace has a brother. Take them one at a time, if they let you."},
	{"z": 3, "type": "hold", "name": "The Gate", "secs": 120, "waves": [{"grunt": 3, "drone": 2}, {"brute": 1, "skitter": 4}, {"lancer": 2}, {"warden": 2, "drone": 2}], "par": 0,
		"brief": "Our engineers need two minutes to open the mountain gate. Buy them."},
	{"z": 3, "type": "boss", "name": "White Widow", "boss": "widow", "waves": [{"widow": 1}], "par": 200,
		"brief": "She nests in the ice. Shoot her legs and she slows down."},
	{"z": 4, "type": "clear", "name": "Assembly Line", "waves": [{"grunt": 5}, {"warden": 2, "drone": 4}, {"brute": 2, "lancer": 1}, {"skitter": 8}, {"brute": 2, "warden": 1, "lancer": 1}], "par": 240,
		"brief": "This is where they are born. New ones come off the line every minute."},
	{"z": 4, "type": "cores", "name": "Power Down", "cores": 6, "waves": [{"turret": 6, "brute": 1}, {"warden": 2, "drone": 3}, {"lancer": 2, "skitter": 4}], "par": 230,
		"brief": "Six Reactors keep the Foundry alive. You are the off switch."},
	{"z": 4, "type": "hold", "name": "No Way Back", "secs": 130, "waves": [{"brute": 1, "grunt": 3}, {"skitter": 7}, {"warden": 2, "lancer": 1}, {"ace": 1}], "par": 0,
		"brief": "The charge is planted. Guard it until it is ready. After that, run."},
	{"z": 4, "type": "boss", "name": "The Foreman", "boss": "foreman", "waves": [{"foreman": 1}], "par": 260,
		"brief": "It gave the order, forty years ago, and nobody told it to stop. Tell it."},
]

const LEVELS := ["Easy", "Normal", "Hard"]
const HURT := [0.55, 1.0, 1.5]          # what a hit on you costs, by difficulty
const TOUGH := [0.8, 1.0, 1.25]         # how much they can take
const SHOOTERS := [2, 3, 5]             # how many may fire at you at a time

static func weapon(id: String) -> Dictionary:
	for w in WEAPONS:
		if w.id == id:
			return w
	return WEAPONS[0]

static func arm(side: String) -> Array:
	return WEAPONS.filter(func(w): return w.side == side)

static func paint(id: String) -> Dictionary:
	for p in PAINTS:
		if p.id == id:
			return p
	return PAINTS[0]

## What comes in wave n (0, 1, 2...) of Survival.
static func survival_wave(n: int, rng: RandomNumberGenerator) -> Dictionary:
	if n % 10 == 9:
		return {["king", "claw", "furnace", "widow", "foreman"][(n / 10) % 5]: 1}
	if n % 5 == 4:
		return {"ace": 1 + n / 20, "drone": 2}
	var w := {}
	var left := 3.0 + n * 1.15
	var cost := {"skitter": 0.7, "grunt": 1.2, "drone": 1.0, "lancer": 2.0, "warden": 2.4, "brute": 4.0}
	var from := {"skitter": 0, "grunt": 1, "drone": 2, "lancer": 3, "warden": 5, "brute": 6}
	var total := 0
	while left > 0.0 and total < 11:
		var can := cost.keys().filter(func(k): return from[k] <= n)
		var k: String = can[rng.randi() % can.size()]
		w[k] = int(w.get(k, 0)) + 1
		left -= cost[k]
		total += 1
	return w

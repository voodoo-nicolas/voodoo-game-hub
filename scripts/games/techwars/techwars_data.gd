extends RefCounted

## TechWars: the lists. Weapons, upgrades, modules, paints, feats, robots, zones, missions. No logic, no nodes.
## Append to lists, never reorder ZONES / MISSIONS: progress is kept by mission index.

## Shown on the Shop screen and the loading screen: raise it with every build that is handed out.
const VERSION := "v2 try 1"

## side r = right arm (gun), l = left arm (heavy). kind: slug, rail, plasma, missile, flame, beam, shell.
## dmg a hit, gap = seconds between shots, heat a shot (flame and beam: a second), spread in radians,
## speed 0 = hits at once, blast = radius of the explosion. limb = more damage to arms, legs, heads and shields.
## price in XP (0 = yours from the start); feat = never sold, it comes with that feat.
const WEAPONS := [
	{"id": "autocannon", "side": "r", "name": "Autocannon", "what": "Fast and steady. Never lets you down.", "kind": "slug", "dmg": 10.0, "gap": 0.115, "heat": 2.6, "spread": 0.010, "speed": 210.0, "n": 1, "blast": 0.0, "reach": 170.0, "price": 0},
	{"id": "scatter", "side": "r", "name": "Scattergun", "what": "Tears off arms up close.", "kind": "slug", "dmg": 11.0, "gap": 0.72, "heat": 13.0, "spread": 0.055, "speed": 190.0, "n": 9, "blast": 0.0, "reach": 60.0, "price": 450},
	{"id": "railgun", "side": "r", "name": "Railgun", "what": "One shot, straight through.", "kind": "rail", "dmg": 120.0, "gap": 1.35, "heat": 27.0, "spread": 0.0, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 260.0, "price": 1000},
	{"id": "plasma", "side": "r", "name": "Plasma Thrower", "what": "Slow fireballs that burst.", "kind": "plasma", "dmg": 36.0, "gap": 0.34, "heat": 8.5, "spread": 0.012, "speed": 85.0, "n": 1, "blast": 3.4, "reach": 150.0, "price": 1700},
	{"id": "missiles", "side": "l", "name": "Missile Pod", "what": "Four missiles that find their way.", "kind": "missile", "dmg": 26.0, "gap": 3.0, "heat": 17.0, "spread": 0.10, "speed": 46.0, "n": 4, "blast": 4.0, "reach": 190.0, "price": 0},
	{"id": "flamer", "side": "l", "name": "Flamethrower", "what": "Melts whatever comes near.", "kind": "flame", "dmg": 95.0, "gap": 0.0, "heat": 22.0, "spread": 0.20, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 19.0, "price": 400},
	{"id": "beam", "side": "l", "name": "Cutter Beam", "what": "Cuts limbs off, one by one.", "kind": "beam", "dmg": 70.0, "gap": 0.0, "heat": 24.0, "spread": 0.0, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 140.0, "price": 900},
	{"id": "mortar", "side": "l", "name": "Siege Mortar", "what": "A heavy shell in a high arc.", "kind": "shell", "dmg": 130.0, "gap": 2.3, "heat": 21.0, "spread": 0.0, "speed": 52.0, "n": 1, "blast": 9.0, "reach": 150.0, "price": 1400},
	{"id": "ripper", "side": "r", "name": "Ripper", "what": "Spinning blades. Nothing keeps its arms.", "kind": "slug", "dmg": 21.0, "gap": 0.20, "heat": 5.0, "spread": 0.008, "speed": 170.0, "n": 1, "blast": 0.0, "reach": 150.0, "limb": 1.7, "price": 0, "feat": "surgeon"},
	{"id": "swarm", "side": "l", "name": "Swarm Pod", "what": "Ten small missiles at once.", "kind": "missile", "dmg": 15.0, "gap": 3.4, "heat": 20.0, "spread": 0.10, "speed": 50.0, "n": 10, "blast": 3.0, "reach": 190.0, "price": 0, "feat": "rival"},
	{"id": "doomsday", "side": "l", "name": "Doomsday", "what": "One shell. One crater.", "kind": "shell", "dmg": 360.0, "gap": 6.0, "heat": 45.0, "spread": 0.0, "speed": 52.0, "n": 1, "blast": 17.0, "reach": 150.0, "price": 0, "feat": "legend"},
]

## Five steps each for XP; the sixth, a prototype, comes with a feat (whatever step you are on).
const UPGRADES := [
	{"id": "plate", "name": "Armor Plates", "what": "+20 armor a step", "feat": "hunter"},
	{"id": "shield", "name": "Shield Coil", "what": "+15 shield a step, and it comes back sooner", "feat": "wall"},
	{"id": "cool", "name": "Cooling", "what": "Weapons cool 14% faster a step", "feat": "collector"},
	{"id": "jets", "name": "Jets", "what": "More dashes and longer jumps", "feat": "eagle"},
	{"id": "optics", "name": "Targeting", "what": "+6% damage to robot parts a step", "feat": "duelist"},
]
const STEP_PRICES := [200, 400, 700, 1100, 1700]

## One module at a time. What each does is in the rules (techwars_engine.gd, "mod").
const MODULES := [
	{"id": "salvage", "name": "Salvager", "what": "25% more XP from every fight", "price": 700},
	{"id": "nano", "name": "Nano Repair", "what": "Armor mends itself, slowly", "price": 1100},
	{"id": "jammer", "name": "Jammer", "what": "Missiles lose you more often", "price": 900},
	{"id": "ram", "name": "Ram Plate", "what": "A dash hits three times as hard", "price": 0, "feat": "crusher"},
	{"id": "siphon", "name": "Siphon", "what": "Every kill feeds your shield", "price": 0, "feat": "reaper"},
	{"id": "wind", "name": "Second Wind", "what": "Survive one deadly hit in every fight", "price": 0, "feat": "untouched"},
]

const PAINTS := [
	{"id": "rust", "name": "Rust Red", "col": "a63d22", "trim": "2e2c2a", "price": 0},
	{"id": "sand", "name": "Desert Sand", "col": "b89257", "trim": "3a3228", "price": 100},
	{"id": "steel", "name": "Bare Steel", "col": "7d868c", "trim": "24282c", "price": 100},
	{"id": "moss", "name": "Moss Green", "col": "55683a", "trim": "23261c", "price": 200},
	{"id": "cobalt", "name": "Cobalt", "col": "2a559c", "trim": "1c2230", "price": 300},
	{"id": "hazard", "name": "Hazard Yellow", "col": "d99a12", "trim": "1d1b18", "price": 400},
	{"id": "ghost", "name": "Ghost White", "col": "cfd2cf", "trim": "33373b", "price": 600},
	{"id": "night", "name": "Night Black", "col": "0b0c0f", "trim": "b8232a", "price": 800},
	{"id": "champion", "name": "Champion Gold", "col": "c9992e", "trim": "17181c", "price": 0, "feat": "champion"},
]

## Feats: things to do in the campaign, in Survival or online. gives = "w:<weapon>", "u:<upgrade>", "m:<module>", "p:<paint>".
## stat: a number kept in the progress file, or worked out there (bosses, stars, wave).
const FEATS := [
	{"id": "crusher", "stat": "cars", "goal": 15, "gives": "m:ram", "name": "Steamroller", "what": "Flatten 15 cars"},
	{"id": "hunter", "stat": "bosses", "goal": 3, "gives": "u:plate", "name": "Big Game", "what": "Win 3 boss missions"},
	{"id": "surgeon", "stat": "parts", "goal": 150, "gives": "w:ripper", "name": "Surgeon", "what": "Shoot off 150 robot parts"},
	{"id": "eagle", "stat": "air", "goal": 30, "gives": "u:jets", "name": "Air Superiority", "what": "Destroy 30 robots while in the air"},
	{"id": "reaper", "stat": "kills", "goal": 400, "gives": "m:siphon", "name": "Scrap Reaper", "what": "Destroy 400 robots"},
	{"id": "wall", "stat": "wave", "goal": 12, "gives": "u:shield", "name": "The Wall", "what": "Reach wave 12 in Survival"},
	{"id": "collector", "stat": "stars", "goal": 60, "gives": "u:cool", "name": "Star Pilot", "what": "Earn 60 stars"},
	{"id": "untouched", "stat": "clean", "goal": 5, "gives": "m:wind", "name": "Untouchable", "what": "Win 5 missions on Hard with armor over half"},
	{"id": "legend", "stat": "bosses", "goal": 10, "gives": "w:doomsday", "name": "Kingslayer", "what": "Win all 10 boss missions"},
	{"id": "rival", "stat": "net_wins", "goal": 1, "gives": "w:swarm", "name": "First Blood", "what": "Win an online battle"},
	{"id": "duelist", "stat": "net_kills", "goal": 25, "gives": "u:optics", "name": "Duelist", "what": "Take down 25 pilots online"},
	{"id": "champion", "stat": "net_wins", "goal": 10, "gives": "p:champion", "name": "Champion", "what": "Win 10 online battles"},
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

## near / far = the distance it likes to keep. gun = its attack. pay = points (a quarter of that in XP).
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
	"pilot": {"name": "Pilot", "body": "biped", "size": 1.1, "hp": 150.0, "speed": 0.0, "turn": 0.0, "near": 0.0, "far": 0.0, "gun": "", "dmg": 0.0, "gap": 9.0, "pay": 100, "col": "a63d22"},
	"hound": {"name": "Iron Hound", "body": "crab", "size": 2.1, "hp": 1000.0, "speed": 8.0, "turn": 1.9, "near": 6.0, "far": 28.0, "gun": "boss", "dmg": 8.0, "gap": 2.6, "pay": 500, "col": "7d6a58", "boss": true, "acts": ["burst", "charge", "burst", "stomp"], "call": {"skitter": 2}},
	"smelter": {"name": "Smelter", "body": "biped", "size": 1.9, "hp": 1250.0, "speed": 4.4, "turn": 1.4, "near": 9.0, "far": 32.0, "gun": "boss", "dmg": 8.0, "gap": 3.2, "pay": 500, "col": "6a3a22", "reactor": true, "boss": true, "acts": ["flame", "burst", "missiles", "flame", "charge"], "call": {}},
	"bulwark": {"name": "The Bulwark", "body": "biped", "size": 2.6, "hp": 3600.0, "speed": 4.6, "turn": 1.1, "near": 9.0, "far": 40.0, "gun": "boss", "dmg": 12.0, "gap": 2.3, "pay": 1800, "col": "2c4a68", "shield": 1100.0, "reactor": true, "boss": true, "acts": ["burst", "charge", "stomp", "missiles", "lance"], "call": {"warden": 2}},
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

## type: clear (every wave), hold (keep the Beacon alive for `secs`), cores (blow up the Reactors), run (touch the `points`
## lights one after the other within `secs`), hunt / boss (that robot). Ten in each place; every fifth is a boss.
## waves: what comes, one after the other; hold and cores send them round again, run sends one at every light.
## par = seconds for the time star.
const MISSIONS := [
	{"z": 0, "type": "clear", "name": "First Steps", "waves": [{"skitter": 3}, {"grunt": 2}, {"grunt": 2, "skitter": 3}], "par": 110,
		"brief": "Pilot, your suit is awake. The machines own this city. Take back one street."},
	{"z": 0, "type": "hold", "name": "The Signal", "secs": 70, "waves": [{"skitter": 3}, {"grunt": 2}, {"drone": 3}, {"grunt": 2, "skitter": 2}], "par": 0,
		"brief": "Our Beacon calls survivors home. They heard it too. Keep it standing."},
	{"z": 0, "type": "run", "name": "Dead Phones", "points": 4, "secs": 140, "waves": [{"skitter": 2}, {"grunt": 2}, {"drone": 2}, {"grunt": 1, "skitter": 2}], "par": 85,
		"brief": "Four old radio masts still work. Touch them all before they jam us."},
	{"z": 0, "type": "cores", "name": "Lights Out", "cores": 3, "waves": [{"turret": 3, "grunt": 2}, {"skitter": 4}, {"grunt": 2, "drone": 2}], "par": 150,
		"brief": "Three Reactors feed this district. Blow them up and the streets go dark."},
	{"z": 0, "type": "boss", "name": "Iron Hound", "boss": "hound", "waves": [{"hound": 1}], "par": 110,
		"brief": "It sniffs for engines, and yours is the loudest in town. Step aside when it runs."},
	{"z": 0, "type": "clear", "name": "Buzzard Season", "waves": [{"drone": 4}, {"drone": 3, "skitter": 3}, {"grunt": 2, "drone": 4}], "par": 130,
		"brief": "They circle over the market. Look up, pilot."},
	{"z": 0, "type": "hold", "name": "School Bus", "secs": 80, "waves": [{"skitter": 4}, {"grunt": 2, "drone": 1}, {"skitter": 3, "grunt": 1}, {"grunt": 3}], "par": 0,
		"brief": "Forty children in one bus, and it will not start. Give us eighty seconds."},
	{"z": 0, "type": "clear", "name": "First Brute", "waves": [{"grunt": 3}, {"skitter": 5}, {"brute": 1, "grunt": 1}], "par": 140,
		"brief": "Something heavy is coming down the avenue. It carries a Reactor on its back."},
	{"z": 0, "type": "cores", "name": "Crane Row", "cores": 4, "waves": [{"turret": 4, "grunt": 2}, {"skitter": 5}, {"drone": 3, "grunt": 2}], "par": 170,
		"brief": "They feed the big one from here. Cut its breakfast."},
	{"z": 0, "type": "boss", "name": "Rust King", "boss": "king", "waves": [{"king": 1}], "par": 150,
		"brief": "It was a crane once. Now it rules. The Reactor on its back is its weak spot."},
	{"z": 1, "type": "clear", "name": "Dead Ships", "waves": [{"drone": 4}, {"grunt": 3, "skitter": 3}, {"lancer": 1, "grunt": 2}, {"brute": 1, "drone": 3}], "par": 170,
		"brief": "Lancers ahead. When you see the red line, dash."},
	{"z": 1, "type": "cores", "name": "Pump Station", "cores": 4, "waves": [{"turret": 4, "lancer": 1}, {"skitter": 5}, {"grunt": 3}], "par": 170,
		"brief": "They pump poison into the last clean bay. Four Reactors. No mercy."},
	{"z": 1, "type": "run", "name": "Low Tide", "points": 5, "secs": 150, "waves": [{"skitter": 3}, {"drone": 3}, {"grunt": 3}, {"lancer": 1, "skitter": 3}], "par": 95,
		"brief": "The sea gave the road back, for two minutes. Follow the lights across."},
	{"z": 1, "type": "clear", "name": "Long Shots", "waves": [{"lancer": 2}, {"grunt": 3, "lancer": 1}, {"lancer": 3, "drone": 2}], "par": 160,
		"brief": "Four Lancers on the docks. Never stand still for longer than a breath."},
	{"z": 1, "type": "hunt", "name": "The Red Ace", "boss": "ace", "waves": [{"ace": 1, "drone": 2}], "par": 100,
		"brief": "One of them learned to fight like a pilot. It has been waiting for you."},
	{"z": 1, "type": "hold", "name": "Lighthouse", "secs": 90, "waves": [{"grunt": 3}, {"drone": 4}, {"skitter": 5}, {"lancer": 1, "grunt": 2}], "par": 0,
		"brief": "The boats are coming home tonight. Somebody has to keep the light on."},
	{"z": 1, "type": "clear", "name": "Container Maze", "waves": [{"skitter": 6}, {"grunt": 4}, {"brute": 1, "skitter": 3}, {"lancer": 2, "grunt": 2}], "par": 190,
		"brief": "They hide between the boxes. So can you."},
	{"z": 1, "type": "run", "name": "Fog Run", "points": 5, "secs": 150, "waves": [{"drone": 3}, {"grunt": 3}, {"skitter": 5}, {"brute": 1}], "par": 105,
		"brief": "You will not see them. They will hear you. Do not stop."},
	{"z": 1, "type": "cores", "name": "Fuel Dock", "cores": 5, "waves": [{"turret": 5, "lancer": 1}, {"grunt": 3, "drone": 2}, {"skitter": 6}], "par": 200,
		"brief": "One spark, and the whole pier goes. Bring five."},
	{"z": 1, "type": "boss", "name": "Harbor Claw", "boss": "claw", "waves": [{"claw": 1}], "par": 170,
		"brief": "Something big walks on the sea floor. Jump when it stamps."},
	{"z": 2, "type": "clear", "name": "Burning Ground", "waves": [{"skitter": 6}, {"warden": 1, "grunt": 2}, {"warden": 2, "drone": 3}, {"brute": 1, "warden": 1, "lancer": 1}], "par": 190,
		"brief": "Wardens carry a shield. Get round them, or break it."},
	{"z": 2, "type": "hold", "name": "Last Convoy", "secs": 100, "waves": [{"grunt": 3}, {"skitter": 5}, {"brute": 1, "drone": 2}, {"warden": 1, "lancer": 1}], "par": 0,
		"brief": "Four hundred people are crossing behind you. Give them a hundred seconds."},
	{"z": 2, "type": "cores", "name": "Fuel Lines", "cores": 5, "waves": [{"turret": 5, "warden": 1}, {"drone": 5}, {"grunt": 3, "lancer": 1}], "par": 200,
		"brief": "The whole refinery is one big bomb. Light it."},
	{"z": 2, "type": "run", "name": "Cinder Run", "points": 5, "secs": 150, "waves": [{"skitter": 5}, {"warden": 1, "drone": 2}, {"grunt": 4}, {"brute": 1, "drone": 2}], "par": 105,
		"brief": "The ground is hot and the bridges are going. Run."},
	{"z": 2, "type": "boss", "name": "The Smelters", "boss": "smelter", "waves": [{"smelter": 2}], "par": 190,
		"brief": "Two of them, and they never leave each other alone. Split them up."},
	{"z": 2, "type": "clear", "name": "Smoke Screen", "waves": [{"lancer": 2, "drone": 2}, {"skitter": 8}, {"warden": 2, "grunt": 2}, {"brute": 2}], "par": 210,
		"brief": "The scanners are blind in here. Trust your eyes."},
	{"z": 2, "type": "hold", "name": "Fire Brigade", "secs": 105, "waves": [{"drone": 4}, {"grunt": 3, "skitter": 3}, {"warden": 2}, {"brute": 1, "grunt": 2}], "par": 0,
		"brief": "Our crews are putting out the last tank. Keep the machines off their backs."},
	{"z": 2, "type": "clear", "name": "Ash Storm", "waves": [{"drone": 6}, {"grunt": 4, "lancer": 1}, {"warden": 2, "skitter": 4}, {"brute": 2, "drone": 2}], "par": 230,
		"brief": "They wait until nobody can see the sky. Then they come all at once."},
	{"z": 2, "type": "cores", "name": "Chimney Row", "cores": 6, "waves": [{"turret": 6, "warden": 1}, {"lancer": 2, "drone": 3}, {"grunt": 4, "skitter": 3}], "par": 230,
		"brief": "Six Reactors under six chimneys. Make them cough."},
	{"z": 2, "type": "boss", "name": "The Furnace", "boss": "furnace", "waves": [{"furnace": 1}], "par": 190,
		"brief": "It burns everything near it. Keep moving, keep your distance."},
	{"z": 3, "type": "clear", "name": "White Silence", "waves": [{"lancer": 3}, {"skitter": 7}, {"brute": 2}, {"warden": 2, "lancer": 2}], "par": 200,
		"brief": "The last army froze right here. Their machines did not."},
	{"z": 3, "type": "run", "name": "Thin Ice", "points": 6, "secs": 175, "waves": [{"drone": 4}, {"skitter": 6}, {"lancer": 2}, {"warden": 2}, {"brute": 1, "drone": 3}], "par": 130,
		"brief": "The lake holds one suit, if it keeps moving. Six lights to the other side."},
	{"z": 3, "type": "cores", "name": "Cold Storage", "cores": 5, "waves": [{"turret": 5, "lancer": 2}, {"warden": 2, "drone": 2}, {"skitter": 8}], "par": 210,
		"brief": "They keep spare Reactors on ice. Warm them up."},
	{"z": 3, "type": "hold", "name": "Snowed In", "secs": 100, "waves": [{"grunt": 4}, {"lancer": 2, "drone": 2}, {"brute": 1, "grunt": 2}, {"warden": 2}], "par": 0,
		"brief": "The doctor needs two hands and a hundred quiet seconds. You are the quiet."},
	{"z": 3, "type": "hunt", "name": "Twin Aces", "boss": "ace", "waves": [{"ace": 2}], "par": 150,
		"brief": "The Ace has a brother. Take them one at a time, if they let you."},
	{"z": 3, "type": "clear", "name": "Avalanche", "waves": [{"skitter": 8}, {"brute": 2}, {"grunt": 4, "lancer": 2}, {"brute": 2, "warden": 1}], "par": 230,
		"brief": "They come down the mountain, and they do not stop for walls."},
	{"z": 3, "type": "run", "name": "Night Mail", "points": 6, "secs": 175, "waves": [{"skitter": 6}, {"warden": 2}, {"drone": 5}, {"lancer": 2, "grunt": 2}, {"brute": 1, "skitter": 4}], "par": 135,
		"brief": "Somebody wrote letters to the last army. Bring them to every camp."},
	{"z": 3, "type": "hold", "name": "The Gate", "secs": 120, "waves": [{"grunt": 3, "drone": 2}, {"brute": 1, "skitter": 4}, {"lancer": 2}, {"warden": 2, "drone": 2}], "par": 0,
		"brief": "Our engineers need two minutes to open the mountain gate. Buy them."},
	{"z": 3, "type": "clear", "name": "Frozen Column", "waves": [{"warden": 3}, {"lancer": 3, "drone": 2}, {"brute": 2, "grunt": 2}, {"warden": 2, "lancer": 2, "skitter": 3}], "par": 250,
		"brief": "Forty machines in a row, asleep. You just woke up the front ones."},
	{"z": 3, "type": "boss", "name": "White Widow", "boss": "widow", "waves": [{"widow": 1}], "par": 200,
		"brief": "She nests in the ice. Shoot her legs and she slows down."},
	{"z": 4, "type": "clear", "name": "Assembly Line", "waves": [{"grunt": 5}, {"warden": 2, "drone": 4}, {"brute": 2, "lancer": 1}, {"skitter": 8}, {"brute": 2, "warden": 1, "lancer": 1}], "par": 240,
		"brief": "This is where they are born. New ones come off the line every minute."},
	{"z": 4, "type": "cores", "name": "Power Down", "cores": 6, "waves": [{"turret": 6, "brute": 1}, {"warden": 2, "drone": 3}, {"lancer": 2, "skitter": 4}], "par": 230,
		"brief": "Six Reactors keep the Foundry alive. You are the off switch."},
	{"z": 4, "type": "run", "name": "Conveyor", "points": 7, "secs": 185, "waves": [{"skitter": 6}, {"grunt": 4, "drone": 2}, {"warden": 2}, {"brute": 1, "lancer": 1}, {"drone": 6}, {"brute": 2}], "par": 150,
		"brief": "Seven doors, and they all close in three minutes. Be on the right side."},
	{"z": 4, "type": "clear", "name": "Quality Control", "waves": [{"lancer": 3, "drone": 3}, {"warden": 3, "grunt": 2}, {"brute": 3}, {"ace": 1, "drone": 3}], "par": 260,
		"brief": "These ones passed every test. You are the next one."},
	{"z": 4, "type": "boss", "name": "The Bulwark", "boss": "bulwark", "waves": [{"bulwark": 1}], "par": 210,
		"brief": "A wall that walks. Break the shield, or get behind it."},
	{"z": 4, "type": "hold", "name": "Overtime", "secs": 125, "waves": [{"brute": 1, "drone": 3}, {"warden": 2, "grunt": 2}, {"lancer": 3}, {"skitter": 8}], "par": 0,
		"brief": "We are copying their plans. All of them. It takes as long as it takes."},
	{"z": 4, "type": "cores", "name": "Seven Hearts", "cores": 7, "waves": [{"turret": 7, "warden": 1}, {"brute": 2, "drone": 2}, {"lancer": 2, "warden": 2}], "par": 260,
		"brief": "The Foreman has seven spare hearts. Leave it with one."},
	{"z": 4, "type": "clear", "name": "Last Shift Out", "waves": [{"skitter": 9}, {"brute": 2, "lancer": 2}, {"warden": 3, "drone": 4}, {"brute": 3, "grunt": 2}, {"ace": 1, "warden": 2}], "par": 320,
		"brief": "Everything that can still walk is walking at you."},
	{"z": 4, "type": "hold", "name": "No Way Back", "secs": 130, "waves": [{"brute": 1, "grunt": 3}, {"skitter": 7}, {"warden": 2, "lancer": 1}, {"ace": 1}], "par": 0,
		"brief": "The charge is planted. Guard it until it is ready. After that, run."},
	{"z": 4, "type": "boss", "name": "The Foreman", "boss": "foreman", "waves": [{"foreman": 1}], "par": 260,
		"brief": "It gave the order, forty years ago, and nobody told it to stop. Tell it."},
]
const PER_PLACE := 10
const BOSS_EVERY := 5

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

static func module(id: String) -> Dictionary:
	for m in MODULES:
		if m.id == id:
			return m
	return {}

static func feat(id: String) -> Dictionary:
	for f in FEATS:
		if f.id == id:
			return f
	return {}

static func is_boss(i: int) -> bool:
	return i >= 0 and i % BOSS_EVERY == BOSS_EVERY - 1

static func paint(id: String) -> Dictionary:
	for p in PAINTS:
		if p.id == id:
			return p
	return PAINTS[0]

## What comes in wave n (0, 1, 2...) of Survival.
static func survival_wave(n: int, rng: RandomNumberGenerator) -> Dictionary:
	if n % 10 == 9:
		return {["king", "claw", "bulwark", "furnace", "widow", "foreman"][(n / 10) % 6]: 1}
	if n % 5 == 4:
		return {"hound": 1} if n == 4 else {"ace": 1 + n / 20, "drone": 2}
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

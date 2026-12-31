extends RefCounted

## TechWars: the lists. Weapons, upgrades, modules, paints, feats, robots, zones, missions. No logic, no nodes.
## Append to lists, never reorder ZONES / MISSIONS: progress is kept by place and number in it, key().

## Shown on the Shop screen and the loading screen: raise it with every build that is handed out.
const VERSION := "PACK 6 / TRY 1"

## side r = right arm (gun), l = left arm (heavy). kind: slug, rail, plasma, missile, flame, beam, shell.
## dmg a hit, gap = seconds between shots, heat a shot (flame and beam: a second), spread in radians,
## speed 0 = hits at once, blast = radius of the explosion. limb = more damage to arms, legs, heads and shields.
## ammo = rounds on board (flame and beam: use 12 a second), make = rounds the suit makes again in a second while that arm rests:
## nobody is ever left without. kg = weight (LEGS carry so much). Any weapon fits either arm; side = the arm it comes on first.
## price in XP (0 = yours from the start); feat = never sold, it comes with that feat.
const WEAPONS := [
	{"id": "autocannon", "side": "r", "name": "Autocannon", "what": "Fast and steady. Never lets you down.", "kind": "slug", "dmg": 10.0, "gap": 0.115, "heat": 2.6, "spread": 0.010, "speed": 210.0, "n": 1, "blast": 0.0, "reach": 170.0, "ammo": 300, "make": 16, "kg": 14, "price": 0},
	{"id": "scatter", "side": "r", "name": "Scattergun", "what": "Tears off arms up close.", "kind": "slug", "dmg": 11.0, "gap": 0.72, "heat": 13.0, "spread": 0.055, "speed": 190.0, "n": 9, "blast": 0.0, "reach": 60.0, "ammo": 48, "make": 1.2, "kg": 16, "price": 450},
	{"id": "railgun", "side": "r", "name": "Railgun", "what": "One shot, straight through.", "kind": "rail", "dmg": 120.0, "gap": 1.35, "heat": 27.0, "spread": 0.0, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 260.0, "ammo": 16, "make": 0.28, "kg": 26, "price": 1000},
	{"id": "plasma", "side": "r", "name": "Plasma Thrower", "what": "Slow fireballs that burst.", "kind": "plasma", "dmg": 36.0, "gap": 0.34, "heat": 8.5, "spread": 0.012, "speed": 85.0, "n": 1, "blast": 3.4, "reach": 150.0, "ammo": 90, "make": 3.2, "kg": 22, "price": 1700},
	{"id": "missiles", "side": "l", "name": "Missile Pod", "what": "Four missiles that find their way.", "kind": "missile", "dmg": 26.0, "gap": 3.0, "heat": 17.0, "spread": 0.10, "speed": 46.0, "n": 4, "blast": 4.0, "reach": 190.0, "ammo": 28, "make": 0.75, "kg": 20, "price": 0},
	{"id": "flamer", "side": "l", "name": "Flamethrower", "what": "Melts whatever comes near.", "kind": "flame", "dmg": 95.0, "gap": 0.0, "heat": 22.0, "spread": 0.20, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 19.0, "ammo": 100, "make": 5, "kg": 18, "price": 400},
	{"id": "beam", "side": "l", "name": "Cutter Beam", "what": "Cuts limbs off, one by one.", "kind": "beam", "dmg": 70.0, "gap": 0.0, "heat": 24.0, "spread": 0.0, "speed": 0.0, "n": 1, "blast": 0.0, "reach": 140.0, "ammo": 100, "make": 6, "kg": 18, "price": 900},
	{"id": "mortar", "side": "l", "name": "Siege Mortar", "what": "A heavy shell in a high arc.", "kind": "shell", "dmg": 130.0, "gap": 2.3, "heat": 21.0, "spread": 0.0, "speed": 52.0, "n": 1, "blast": 9.0, "reach": 150.0, "ammo": 12, "make": 0.2, "kg": 30, "price": 1400},
	{"id": "ripper", "side": "r", "name": "Ripper", "what": "Spinning blades. Nothing keeps its arms.", "kind": "slug", "dmg": 21.0, "gap": 0.20, "heat": 5.0, "spread": 0.008, "speed": 170.0, "n": 1, "blast": 0.0, "reach": 150.0, "limb": 1.7, "ammo": 150, "make": 4.5, "kg": 20, "price": 0, "feat": "surgeon"},
	{"id": "swarm", "side": "l", "name": "Swarm Pod", "what": "Ten small missiles at once.", "kind": "missile", "dmg": 15.0, "gap": 3.4, "heat": 20.0, "spread": 0.10, "speed": 50.0, "n": 10, "blast": 3.0, "reach": 190.0, "ammo": 60, "make": 1.6, "kg": 24, "price": 0, "feat": "rival"},
	{"id": "doomsday", "side": "l", "name": "Doomsday", "what": "One shell. One crater.", "kind": "shell", "dmg": 360.0, "gap": 6.0, "heat": 45.0, "spread": 0.0, "speed": 52.0, "n": 1, "blast": 17.0, "reach": 150.0, "ammo": 3, "make": 0.025, "kg": 40, "price": 0, "feat": "legend"},
]

const DRINK := 12.0                      # what fire and beam use up in a second

## The suit itself, part by part: the hangar builds one of each into a mech of your own. kg weighs on the legs, load = what
## legs carry before they slow down. armor, shield, run (energy for dash and sprint), jet, are added; speed, jump, cool, ammo,
## steady, bay are shares (0.1 = 10% more). price in XP, or won = the mission whose boss leaves it behind (Data.key order).
const FRAMES := [
	{"id": "strider", "slot": "legs", "name": "Strider Legs", "what": "Two good legs. They have never complained.", "kg": 0, "load": 100, "price": 0},
	{"id": "runner", "slot": "legs", "name": "Runner Legs", "what": "Bent backwards like a bird's: faster, and they jump higher.", "kg": 0, "load": 100, "speed": 0.17, "jump": 0.35, "price": 500},
	{"id": "pillar", "slot": "legs", "name": "Pillar Legs", "what": "The Rust King's own. They carry anything.", "kg": 0, "load": 150, "armor": 35, "price": 0, "won": 9},
	{"id": "quad", "slot": "legs", "name": "Quad Legs", "what": "Four legs from the Harbor Claw. Steady aim, and no wave knocks you over.", "kg": 0, "load": 128, "steady": 0.6, "price": 0, "won": 24},
	{"id": "hover", "slot": "legs", "name": "Hover Skirt", "what": "Floats: over water, over fire, over wreckage.", "kg": 0, "load": 106, "speed": 0.10, "price": 1500},
	{"id": "pilot", "slot": "torso", "name": "Pilot Core", "what": "What you woke up in.", "kg": 26, "price": 0},
	{"id": "cage", "slot": "torso", "name": "Wasp Cage", "what": "Hardly there. Neither is the weight.", "kg": 12, "run": 30, "price": 400},
	{"id": "bunker", "slot": "torso", "name": "Bunker", "what": "A small house with a door for one.", "kg": 36, "armor": 55, "price": 1200},
	{"id": "twin", "slot": "torso", "name": "Twin Reactor", "what": "Torn out of the Furnace. Energy and shield come back faster.", "kg": 30, "charge": 0.45, "shield": 20, "cool": 0.1, "price": 0, "won": 39},
	{"id": "visor", "slot": "head", "name": "Visor", "what": "Two eyes and a windscreen wiper.", "kg": 6, "price": 0},
	{"id": "owl", "slot": "head", "name": "Owl Eyes", "what": "Sees far in the dark, and the map reaches further.", "kg": 7, "sight": 60, "price": 300},
	{"id": "horn", "slot": "head", "name": "Hound Horns", "what": "The Iron Hound will not miss them. A dash hits twice as hard.", "kg": 9, "armor": 15, "ram": 1.0, "price": 0, "won": 4},
	{"id": "hawk", "slot": "head", "name": "Hawk Scope", "what": "+12% damage to robot parts.", "kg": 9, "limb": 0.12, "price": 800},
	{"id": "pack", "slot": "back", "name": "Jet Pack", "what": "Up, and mostly down again.", "kg": 10, "price": 0},
	{"id": "wings", "slot": "back", "name": "Big Wings", "what": "+60 jet fuel: much longer flights.", "kg": 13, "jet": 60, "price": 700},
	{"id": "radiator", "slot": "back", "name": "Radiator", "what": "Guns cool 30% faster.", "kg": 12, "cool": 0.3, "price": 600},
	{"id": "drum", "slot": "back", "name": "Ammo Drum", "what": "60% more ammo for both arms.", "kg": 14, "ammo": 0.6, "price": 600},
	{"id": "hive", "slot": "back", "name": "Drone Hive", "what": "Drones are ready again in half the time.", "kg": 13, "bay": 1.0, "price": 900},
]
const SLOTS := ["head", "torso", "back", "legs"]
const START_BUILD := {"head": "visor", "torso": "pilot", "back": "pack", "legs": "strider"}

## One drone at a time, launched in the fight. wait = seconds until the next one is ready.
const DRONES := [
	{"id": "scout", "name": "Eagle Drone", "what": "Climbs up and shows you the whole field from above. What it has seen stays marked for a while.", "wait": 40.0, "price": 0},
	{"id": "wasp", "name": "Wasp Drone", "what": "You fly it yourself. Steer it into something: it explodes.", "wait": 28.0, "price": 500},
	{"id": "gunner", "name": "Wingman", "what": "Flies beside you for 25 seconds and shoots any machine near you.", "wait": 55.0, "price": 1000},
	{"id": "medic", "name": "Welder Drone", "what": "Mends your armor for 12 seconds.", "wait": 60.0, "price": 900},
	{"id": "decoy", "name": "Decoy", "what": "A suit made of light. The machines shoot at it, not at you.", "wait": 42.0, "price": 700},
]

## Things found on the missions: every campaign mission hides one yellow crate. Mission i holds chip i % 15, so each place has
## all fifteen, and the same chip from the next place makes it stronger (up to mark 5). Fitted in the hangar, CHIP_SLOTS at once.
## stat: what it adds to in the kit, by = how much a mark.
const CHIPS := [
	{"id": "plating", "name": "Reactive Plate", "what": "+8 armor a mark", "stat": "armor", "by": 8.0},
	{"id": "feeder", "name": "Auto Feeder", "what": "+10% ammo a mark", "stat": "ammo", "by": 0.10},
	{"id": "servo", "name": "Leg Servo", "what": "+2.5% walking speed a mark", "stat": "speed", "by": 0.025},
	{"id": "coolant", "name": "Coolant Loop", "what": "Guns cool 5% faster a mark", "stat": "cool", "by": 0.05},
	{"id": "warhead", "name": "Big Warhead", "what": "+15% drone damage a mark", "stat": "warhead", "by": 0.15},
	{"id": "valve", "name": "Jet Valve", "what": "+10 jet fuel a mark", "stat": "jet", "by": 10.0},
	{"id": "coil", "name": "Spare Coil", "what": "+6 shield a mark", "stat": "shield", "by": 6.0},
	{"id": "barrel", "name": "Long Barrel", "what": "+2.5% weapon damage a mark", "stat": "force", "by": 0.025},
	{"id": "cell", "name": "Power Cell", "what": "+8 running energy a mark", "stat": "run", "by": 8.0},
	{"id": "gyro", "name": "Gyro", "what": "10% steadier aim a mark", "stat": "steady", "by": 0.10},
	{"id": "spike", "name": "Wrecking Spike", "what": "+20% damage to buildings a mark", "stat": "wreck", "by": 0.20},
	{"id": "lens", "name": "Focus Lens", "what": "+4% damage to robot parts a mark", "stat": "limb", "by": 0.04},
	{"id": "magnet", "name": "Scrap Magnet", "what": "+4% XP a mark", "stat": "xp", "by": 0.04},
	{"id": "rotor", "name": "Drone Rotor", "what": "Drones are ready 12% sooner a mark", "stat": "bay", "by": 0.12},
	{"id": "patch", "name": "Repair Gel", "what": "Repair packs mend 20% more a mark", "stat": "gel", "by": 0.20},
]
const CHIP_SLOTS := 3
const CRATE_XP := 60                     # what a crate pays on top

## Missions at night: without night vision there is nothing to see but eyes and fire.
const NIGHT := [5, 10, 20, 25, 37, 43, 51, 53, 67, 72]

## Five steps each for XP; the sixth, a prototype, comes with a feat (whatever step you are on). They go on the suit you have,
## whatever it is built of, and each is a plain gain (owner 2026-12-31): the only price is a little weight (kg), and the Engine
## carries that. gives: what a step adds to the numbers of suit(); load = how much more it can carry.
const UPGRADES := [
	{"id": "plate", "name": "Armor Plates", "what": "+20 armor a step, and a little more to carry", "feat": "hunter", "kg": 3, "gives": {"armor": 20.0}},
	{"id": "engine", "name": "Engine", "what": "Carries more and walks faster", "kg": 0, "gives": {"load": 8.0, "speed": 0.02}},
	{"id": "guns", "name": "Gun Power", "what": "+5% weapon damage a step", "kg": 1, "gives": {"force": 0.05}},
	{"id": "shield", "name": "Shield Coil", "what": "+15 shield a step, and it comes back sooner", "feat": "wall", "kg": 1, "gives": {"shield": 15.0}},
	{"id": "mags", "name": "Magazines", "what": "+12% ammo a step for both arms", "kg": 1, "gives": {"ammo": 0.12}},
	{"id": "cool", "name": "Cooling", "what": "Weapons cool 14% faster a step", "feat": "collector", "kg": 1, "gives": {"cool": 0.14}},
	{"id": "jets", "name": "Jets", "what": "More jet fuel, and it lasts longer", "feat": "eagle", "kg": 1, "gives": {"jet": 12.0}},
	{"id": "optics", "name": "Targeting", "what": "+6% damage to robot parts a step", "feat": "duelist", "kg": 0, "gives": {"limb": 0.06}},
]
const STEP_PRICES := [80, 160, 320, 600, 1000]          # the first one is within reach after the first mission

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
	{"id": "bloom", "name": "Rustbloom Pink", "col": "d8437f", "trim": "2c3a22", "price": 0, "feat": "gardener"},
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
	{"id": "gardener", "stat": "blooms", "goal": 60, "gives": "p:bloom", "name": "Green Thumb", "what": "Gather 60 Rustblooms"},
	{"id": "untouched", "stat": "clean", "goal": 5, "gives": "m:wind", "name": "Untouchable", "what": "Win 5 missions on Hard with armor over half"},
	{"id": "legend", "stat": "bosses", "goal": 10, "gives": "w:doomsday", "name": "Kingslayer", "what": "Win 10 boss missions"},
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
	"ball": {
		"core": [Vector3(0, 1.0, 0), 1.0, 0.0, 1.0],
		"head": [Vector3(0, 1.05, -0.78), 0.36, 0.35, 1.8]},
	"tank": {
		"core": [Vector3(0, 1.25, 0.2), 1.30, 0.0, 1.0],
		"head": [Vector3(0, 2.45, 0.1), 0.80, 0.45, 1.5],
		"arm_r": [Vector3(0, 2.45, -1.7), 0.42, 0.28, 0.4],
		"leg_r": [Vector3(1.55, 0.7, 0), 0.85, 0.40, 0.4],
		"leg_l": [Vector3(-1.55, 0.7, 0), 0.85, 0.40, 0.4]},
	"flyer": {
		"core": [Vector3(0, 0, 0), 1.20, 0.0, 1.0],
		"head": [Vector3(0, -0.25, -1.35), 0.45, 0.40, 1.8],
		"leg_r": [Vector3(1.75, 0.1, 0.1), 0.68, 0.35, 0.6],
		"leg_l": [Vector3(-1.75, 0.1, 0.1), 0.68, 0.35, 0.6]},
	"mast": {
		"core": [Vector3(0, 1.25, 0.1), 0.92, 0.0, 1.0],
		"head": [Vector3(0, 3.3, 0), 0.75, 0.45, 1.5],
		"leg_r": [Vector3(1.35, 0.8, 0), 0.62, 0.40, 0.5],
		"leg_l": [Vector3(-1.35, 0.8, 0), 0.62, 0.40, 0.5]},
	"mite": {
		"core": [Vector3(0, 0.75, 0), 0.85, 0.0, 1.0]},
	"hopper": {
		"core": [Vector3(0, 1.65, 0.1), 0.90, 0.0, 1.0],
		"head": [Vector3(0, 1.85, -1.15), 0.44, 0.30, 1.8],
		"leg_r": [Vector3(0.95, 1.6, 0.75), 0.60, 0.36, 0.5],
		"leg_l": [Vector3(-0.95, 1.6, 0.75), 0.60, 0.36, 0.5]},
	"worm": {
		"core": [Vector3(0, 1.7, 0), 1.05, 0.0, 1.0],
		"head": [Vector3(0, 3.7, -0.75), 0.74, 0.45, 1.8]},
	"car": {
		"core": [Vector3(0, 1.75, 0.1), 1.25, 0.0, 1.0],
		"head": [Vector3(0, 1.65, -2.05), 0.50, 0.30, 1.8],
		"leg_r": [Vector3(1.45, 0.9, 0), 0.75, 0.36, 0.5],
		"leg_l": [Vector3(-1.45, 0.9, 0), 0.75, 0.36, 0.5]},
	"core": {
		"core": [Vector3(0, 2.2, 0), 1.7, 0.0, 1.0]},
	"beacon": {
		"core": [Vector3(0, 2.5, 0), 1.6, 0.0, 1.0]},
	"hauler": {
		"core": [Vector3(0, 2.0, 0), 2.1, 0.0, 1.0]},
}

## front = the share of a hit from the front that gets through; hide = nearly unseen until it strikes or is hit; jam = your
## map, compass and missiles are blind while it stands near; dome = a bubble that stops shots from outside; perch = stands on a
## roof. guns: boom (runs up and explodes), cannon, bombs (over your head), mend (its friends), mortar (over the roofs).
## Pack 6: mites come three at a time; dig = goes under the street and comes up beside you; leap = over the houses; sleep = a
## wrecked car until you are close; fly = a walker on jets (shoot a leg off and it falls); arc = drains your jets and running
## energy; hive = lets mites out until the core on its back is gone; hurl = throws cars.
## near / far = the distance it likes to keep. gun = its attack. pay = points (SCRAP of that in XP).
const ROBOTS := {
	"skitter": {"name": "Skitter", "body": "crab", "size": 0.85, "hp": 46.0, "speed": 11.0, "turn": 5.0, "near": 0.0, "far": 4.0, "gun": "bite", "dmg": 9.0, "gap": 1.1, "pay": 40, "col": "94602a"},
	"grunt": {"name": "Rifleman", "body": "biped", "size": 1.0, "hp": 95.0, "speed": 5.6, "turn": 2.6, "near": 16.0, "far": 42.0, "gun": "burst", "dmg": 6.0, "gap": 2.3, "pay": 60, "col": "647040"},
	"drone": {"name": "Buzzard", "body": "drone", "size": 1.0, "hp": 38.0, "speed": 10.0, "turn": 4.0, "near": 10.0, "far": 30.0, "gun": "burst", "dmg": 4.0, "gap": 1.9, "pay": 50, "col": "9a8a34"},
	"lancer": {"name": "Lancer", "body": "biped", "size": 1.12, "hp": 85.0, "speed": 5.0, "turn": 2.2, "near": 40.0, "far": 85.0, "gun": "lance", "dmg": 26.0, "gap": 4.2, "pay": 90, "col": "b8a878"},
	"warden": {"name": "Warden", "body": "biped", "size": 1.08, "hp": 130.0, "speed": 5.0, "turn": 1.7, "near": 5.0, "far": 14.0, "gun": "scatter", "dmg": 5.0, "gap": 2.4, "pay": 110, "col": "33608a", "shield": 170.0},
	"brute": {"name": "Brute", "body": "biped", "size": 1.5, "hp": 330.0, "speed": 4.0, "turn": 1.4, "near": 14.0, "far": 50.0, "gun": "missiles", "dmg": 11.0, "gap": 4.6, "pay": 200, "col": "99501c", "reactor": true},
	"roller": {"name": "Tumbler", "body": "ball", "size": 0.9, "hp": 42.0, "speed": 13.5, "turn": 6.0, "near": 0.0, "far": 3.0, "gun": "boom", "dmg": 24.0, "gap": 0.6, "pay": 45, "col": "b0481c"},
	"ghost": {"name": "Ghost", "body": "biped", "size": 0.98, "hp": 90.0, "speed": 9.0, "turn": 4.0, "near": 0.0, "far": 4.0, "gun": "bite", "dmg": 16.0, "gap": 1.5, "pay": 110, "col": "3e4c58", "hide": true},
	"tank": {"name": "Crawler", "body": "tank", "size": 1.15, "hp": 280.0, "speed": 3.6, "turn": 0.9, "near": 22.0, "far": 75.0, "gun": "cannon", "dmg": 24.0, "gap": 3.8, "pay": 190, "col": "5c6238", "front": 0.4, "reactor": true},
	"bomber": {"name": "Vulture", "body": "flyer", "size": 1.35, "hp": 140.0, "speed": 14.0, "turn": 1.5, "near": 0.0, "far": 3.0, "gun": "bombs", "dmg": 15.0, "gap": 4.5, "pay": 150, "col": "6a4a58"},
	"welder": {"name": "Welder", "body": "drone", "size": 0.95, "hp": 55.0, "speed": 9.0, "turn": 4.0, "near": 34.0, "far": 60.0, "gun": "mend", "dmg": 13.0, "gap": 0.8, "pay": 110, "col": "3a8a5c"},
	"howitzer": {"name": "Howitzer", "body": "crab", "size": 1.35, "hp": 140.0, "speed": 5.0, "turn": 1.6, "near": 45.0, "far": 95.0, "gun": "mortar", "dmg": 15.0, "gap": 5.0, "pay": 120, "col": "7a5a2c"},
	"static": {"name": "Static Mast", "body": "mast", "size": 1.15, "hp": 110.0, "speed": 5.5, "turn": 2.2, "near": 28.0, "far": 58.0, "gun": "burst", "dmg": 4.0, "gap": 3.0, "pay": 130, "col": "5a4a8a", "jam": true},
	"umbrella": {"name": "Umbrella Mast", "body": "mast", "size": 1.45, "hp": 190.0, "speed": 3.8, "turn": 1.6, "near": 14.0, "far": 34.0, "gun": "", "dmg": 0.0, "gap": 9.0, "pay": 160, "col": "2f7a86", "dome": 220.0},
	"sniper": {"name": "Roofjack", "body": "biped", "size": 1.0, "hp": 62.0, "speed": 0.0, "turn": 2.4, "near": 0.0, "far": 130.0, "gun": "lance", "dmg": 22.0, "gap": 4.4, "pay": 110, "col": "8a7e60", "perch": true},
	"mite": {"name": "Mite", "body": "mite", "size": 0.9, "hp": 17.0, "speed": 13.0, "turn": 7.0, "near": 0.0, "far": 3.0, "gun": "bite", "dmg": 4.5, "gap": 1.0, "pay": 14, "col": "a8741c"},
	"hopper": {"name": "Leaper", "body": "hopper", "size": 1.15, "hp": 78.0, "speed": 6.0, "turn": 3.6, "near": 18.0, "far": 44.0, "gun": "leap", "dmg": 15.0, "gap": 2.4, "pay": 85, "col": "5e7a34"},
	"wreck": {"name": "Junker", "body": "car", "size": 1.0, "hp": 135.0, "speed": 10.5, "turn": 2.6, "near": 0.0, "far": 5.0, "gun": "ram", "dmg": 17.0, "gap": 1.9, "pay": 95, "col": "7c4430", "sleep": true},
	"jet": {"name": "Jet Trooper", "body": "biped", "size": 1.0, "hp": 82.0, "speed": 9.0, "turn": 3.0, "near": 16.0, "far": 42.0, "gun": "burst", "dmg": 5.0, "gap": 2.2, "pay": 95, "col": "8c3a34", "fly": 10.0},
	"coil": {"name": "Coil", "body": "mast", "size": 1.2, "hp": 125.0, "speed": 7.0, "turn": 2.6, "near": 7.0, "far": 13.0, "gun": "arc", "dmg": 8.0, "gap": 2.6, "pay": 120, "col": "2f5f88"},
	"hurler": {"name": "Hurler", "body": "biped", "size": 1.6, "hp": 300.0, "speed": 4.2, "turn": 1.5, "near": 24.0, "far": 62.0, "gun": "hurl", "dmg": 24.0, "gap": 3.8, "pay": 190, "col": "77663a", "reactor": true},
	"digger": {"name": "Digger", "body": "worm", "size": 1.2, "hp": 170.0, "speed": 11.0, "turn": 2.6, "near": 0.0, "far": 30.0, "gun": "dig", "dmg": 20.0, "gap": 1.6, "pay": 150, "col": "7a4a2c", "dig": true},
	"hive": {"name": "Hive", "body": "crab", "size": 1.9, "hp": 300.0, "speed": 3.4, "turn": 1.3, "near": 30.0, "far": 62.0, "gun": "hive", "dmg": 5.0, "gap": 6.0, "pay": 200, "col": "84642a", "reactor": true},
	"turret": {"name": "Sentry Gun", "body": "turret", "size": 1.1, "hp": 120.0, "speed": 0.0, "turn": 1.8, "near": 0.0, "far": 75.0, "gun": "burst", "dmg": 6.0, "gap": 2.0, "pay": 60, "col": "74694a"},
	"core": {"name": "Reactor", "body": "core", "size": 1.0, "hp": 240.0, "speed": 0.0, "turn": 0.0, "near": 0.0, "far": 0.0, "gun": "", "dmg": 0.0, "gap": 9.0, "pay": 120, "col": "4a4e52"},
	"beacon": {"name": "Beacon", "body": "beacon", "size": 1.0, "hp": 850.0, "speed": 0.0, "turn": 0.0, "near": 0.0, "far": 0.0, "gun": "", "dmg": 0.0, "gap": 9.0, "pay": 0, "col": "8c9298"},
	"hauler": {"name": "Hauler", "body": "hauler", "size": 1.0, "hp": 900.0, "speed": 4.2, "turn": 1.2, "near": 0.0, "far": 0.0, "gun": "", "dmg": 0.0, "gap": 9.0, "pay": 0, "col": "c8a23a"},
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

## A mission is a chain of objectives: "way" lists them, main = the one the mission is named after (its own type, waves, par).
## type: clear (every wave), hold (keep the Beacon alive for `secs`), cores (blow up the Reactors), run (touch the `points`
## lights one after the other within `secs`), go (the same on foot over long ways, without a clock), hunt / boss (that robot),
## escort (a truck drives through the field: keep it whole).
## In "way": clear:<waves>, hold:<seconds>, escort:<metres>, cores:<how many>, run:<lights>, go:<lights>, hunt:<robot>; goals() makes the waves.
## Fifteen in each place; every fifth is a boss. The first ten of a place are the campaign of pack 1: see key().
## waves: what comes, one after the other; hold and cores send them round again, run and go send one at every light.
## par = seconds for the time star (of the main objective; the rest is added by par()).
const MISSIONS := [
	{"z": 0, "type": "clear", "name": "First Steps", "way": "main/go:3/clear:2/hold:40/clear:3", "waves": [{"skitter": 3}, {"grunt": 2}, {"grunt": 2, "skitter": 3}], "par": 110,
		"brief": "Pilot, your suit is awake. The machines own this city. Take back one street."},
	{"z": 0, "type": "hold", "name": "The Signal", "way": "go:4/clear:3/cores:2/main/clear:2", "secs": 70, "waves": [{"skitter": 3}, {"grunt": 2}, {"drone": 3}, {"grunt": 2, "skitter": 2}], "par": 0,
		"brief": "Our Beacon calls survivors home. They heard it too. Keep it standing."},
	{"z": 0, "type": "run", "name": "Dead Phones", "way": "clear:2/main/go:4/hold:45/run:4", "points": 4, "secs": 140, "waves": [{"skitter": 2}, {"grunt": 2}, {"drone": 2}, {"grunt": 1, "skitter": 2}], "par": 85,
		"brief": "Four old radio masts still work. Touch them all before they jam us."},
	{"z": 0, "type": "cores", "name": "Lights Out", "way": "go:4/clear:2/hold:45/main/run:4", "cores": 3, "waves": [{"turret": 3, "grunt": 2}, {"skitter": 4}, {"grunt": 2, "drone": 2}], "par": 150,
		"brief": "Three Reactors feed this district. Blow them up and the streets go dark."},
	{"z": 0, "type": "boss", "name": "Iron Hound", "way": "go:3/clear:2/cores:2/run:4/main", "boss": "hound", "waves": [{"hound": 1}], "par": 110,
		"brief": "It sniffs for engines, and yours is the loudest in town. Step aside when it runs."},
	{"z": 0, "type": "clear", "name": "Buzzard Season", "way": "run:4/clear:2/main/hold:50/clear:2", "waves": [{"drone": 4}, {"drone": 3, "skitter": 3}, {"grunt": 2, "drone": 4}], "par": 130,
		"brief": "They circle over the market. Look up, pilot."},
	{"z": 0, "type": "hold", "name": "School Bus", "way": "go:4/clear:2/main/cores:2/run:5", "secs": 80, "waves": [{"skitter": 4}, {"grunt": 2, "drone": 1}, {"skitter": 3, "grunt": 1}, {"grunt": 3}], "par": 0,
		"brief": "Forty children in one bus, and it will not start. Give us eighty seconds."},
	{"z": 0, "type": "clear", "name": "First Brute", "way": "clear:2/go:4/cores:3/main/escort:117", "waves": [{"grunt": 3}, {"skitter": 5}, {"brute": 1, "grunt": 1}], "par": 140,
		"brief": "Something heavy is coming down the avenue. It carries a Reactor on its back."},
	{"z": 0, "type": "cores", "name": "Crane Row", "way": "go:5/clear:2/main/clear:3/run:4", "cores": 4, "waves": [{"turret": 4, "grunt": 2}, {"skitter": 5}, {"drone": 3, "grunt": 2}], "par": 170,
		"brief": "They feed the big one from here. Cut its breakfast."},
	{"z": 0, "type": "boss", "name": "Rust King", "way": "go:4/cores:3/clear:3/hold:45/main", "boss": "king", "waves": [{"king": 1}], "par": 150,
		"brief": "It was a crane once. Now it rules. The Reactor on its back is its weak spot."},
	{"z": 0, "type": "clear", "name": "Night Market", "way": "go:4/clear:2/cores:3/main/run:5", "n": 4,
		"brief": "Lights are burning in the market, and nobody paid the bill. Go and look."},
	{"z": 0, "type": "hold", "name": "Water Tower", "way": "go:4/clear:3/cores:3/main/clear:2", "n": 80,
		"brief": "One clean tank left in the whole city. They want to drain it."},
	{"z": 0, "type": "go", "name": "Tram Line 9", "way": "clear:3/main/escort:122/cores:3/clear:2", "n": 7,
		"brief": "Walk the old tram line from end to end. Tomorrow, people will follow it."},
	{"z": 0, "type": "cores", "name": "Scrap Yard", "way": "go:5/clear:3/main/hold:50/run:5", "n": 5,
		"brief": "They melt our cars down to build more of themselves. Shut it."},
	{"z": 0, "type": "boss", "name": "The Pack", "way": "go:5/clear:3/cores:3/run:5/main", "boss": "hound", "waves": [{"hound": 2}], "par": 150,
		"brief": "The Hound had a family. Two of them, and they hunt together."},
	{"z": 1, "type": "clear", "name": "Dead Ships", "way": "go:4/main/cores:3/hold:50/clear:2", "waves": [{"drone": 4}, {"grunt": 3, "skitter": 3}, {"lancer": 1, "grunt": 2}, {"brute": 1, "drone": 3}], "par": 170,
		"brief": "Lancers ahead. When you see the red line, dash."},
	{"z": 1, "type": "cores", "name": "Pump Station", "way": "clear:2/go:5/main/run:4/clear:3", "cores": 4, "waves": [{"turret": 4, "lancer": 1}, {"skitter": 5}, {"grunt": 3}], "par": 170,
		"brief": "They pump poison into the last clean bay. Four Reactors. No mercy."},
	{"z": 1, "type": "run", "name": "Low Tide", "way": "clear:3/main/escort:127/cores:3/go:5", "points": 5, "secs": 150, "waves": [{"skitter": 3}, {"drone": 3}, {"grunt": 3}, {"lancer": 1, "skitter": 3}], "par": 95,
		"brief": "The sea gave the road back, for two minutes. Follow the lights across."},
	{"z": 1, "type": "clear", "name": "Long Shots", "way": "go:4/clear:2/run:5/main/cores:3", "waves": [{"lancer": 2}, {"grunt": 3, "lancer": 1}, {"lancer": 3, "drone": 2}], "par": 160,
		"brief": "Four Lancers on the docks. Never stand still for longer than a breath."},
	{"z": 1, "type": "hunt", "name": "The Red Ace", "way": "go:5/clear:3/cores:3/hold:50/main", "boss": "ace", "waves": [{"ace": 1, "drone": 2}], "par": 100,
		"brief": "One of them learned to fight like a pilot. It has been waiting for you."},
	{"z": 1, "type": "hold", "name": "Lighthouse", "way": "run:5/clear:2/cores:3/go:4/main/clear:2", "secs": 90, "waves": [{"grunt": 3}, {"drone": 4}, {"skitter": 5}, {"lancer": 1, "grunt": 2}], "par": 0,
		"brief": "The boats are coming home tonight. Somebody has to keep the light on."},
	{"z": 1, "type": "clear", "name": "Container Maze", "way": "go:5/main/hold:55/cores:3/run:5", "waves": [{"skitter": 6}, {"grunt": 4}, {"brute": 1, "skitter": 3}, {"lancer": 2, "grunt": 2}], "par": 190,
		"brief": "They hide between the boxes. So can you."},
	{"z": 1, "type": "run", "name": "Fog Run", "way": "go:4/clear:2/cores:3/clear:2/main/escort:132", "points": 5, "secs": 150, "waves": [{"drone": 3}, {"grunt": 3}, {"skitter": 5}, {"brute": 1}], "par": 105,
		"brief": "You will not see them. They will hear you. Do not stop."},
	{"z": 1, "type": "cores", "name": "Fuel Dock", "way": "clear:3/go:5/hold:50/main/run:5", "cores": 5, "waves": [{"turret": 5, "lancer": 1}, {"grunt": 3, "drone": 2}, {"skitter": 6}], "par": 200,
		"brief": "One spark, and the whole pier goes. Bring five."},
	{"z": 1, "type": "boss", "name": "Harbor Claw", "way": "go:5/clear:3/run:5/cores:3/hold:50/main", "boss": "claw", "waves": [{"claw": 1}], "par": 170,
		"brief": "Something big walks on the sea floor. Jump when it stamps."},
	{"z": 1, "type": "clear", "name": "Oil Slick", "way": "go:5/cores:3/main/hold:55/run:5/clear:2", "n": 4,
		"brief": "The water burns if you look at it wrong. Look at it wrong."},
	{"z": 1, "type": "hold", "name": "Last Ferry", "way": "run:5/clear:3/cores:4/go:5/main/clear:2", "n": 95,
		"brief": "The last ferry is loading. It will not come a second time."},
	{"z": 1, "type": "go", "name": "Breakwater", "way": "clear:3/main/cores:4/escort:137/hunt:hound/clear:2", "n": 8,
		"brief": "Walk the sea wall to its end. Every light you pass shows the boats the way."},
	{"z": 1, "type": "cores", "name": "Salt Works", "way": "go:5/clear:3/hold:55/main/run:5/hunt:ace", "n": 6,
		"brief": "Salt eats iron. Their Reactors keep it off. Help the salt."},
	{"z": 1, "type": "boss", "name": "King Tide", "way": "go:6/clear:3/cores:4/hold:55/run:5/main", "boss": "claw", "waves": [{"king": 1}, {"claw": 1}], "par": 300,
		"brief": "The King is back from the scrapyard, and it has made a friend."},
	{"z": 2, "type": "clear", "name": "Burning Ground", "way": "go:5/main/cores:3/hold:55/run:5/clear:2", "waves": [{"skitter": 6}, {"warden": 1, "grunt": 2}, {"warden": 2, "drone": 3}, {"brute": 1, "warden": 1, "lancer": 1}], "par": 190,
		"brief": "Wardens carry a shield. Get round them, or break it."},
	{"z": 2, "type": "hold", "name": "Last Convoy", "way": "clear:2/go:5/cores:4/clear:2/main/run:5", "secs": 100, "waves": [{"grunt": 3}, {"skitter": 5}, {"brute": 1, "drone": 2}, {"warden": 1, "lancer": 1}], "par": 0,
		"brief": "Four hundred people are crossing behind you. Give them a hundred seconds."},
	{"z": 2, "type": "cores", "name": "Fuel Lines", "way": "go:5/clear:3/escort:142/main/run:5/clear:2", "cores": 5, "waves": [{"turret": 5, "warden": 1}, {"drone": 5}, {"grunt": 3, "lancer": 1}], "par": 200,
		"brief": "The whole refinery is one big bomb. Light it."},
	{"z": 2, "type": "run", "name": "Cinder Run", "way": "clear:3/cores:3/main/hold:55/go:5/hunt:ace", "points": 5, "secs": 150, "waves": [{"skitter": 5}, {"warden": 1, "drone": 2}, {"grunt": 4}, {"brute": 1, "drone": 2}], "par": 105,
		"brief": "The ground is hot and the bridges are going. Run."},
	{"z": 2, "type": "boss", "name": "The Smelters", "way": "go:5/clear:3/cores:4/run:5/clear:2/main", "boss": "smelter", "waves": [{"smelter": 2}], "par": 190,
		"brief": "Two of them, and they never leave each other alone. Split them up."},
	{"z": 2, "type": "clear", "name": "Smoke Screen", "way": "run:5/main/go:5/hold:60/cores:4/clear:2", "waves": [{"lancer": 2, "drone": 2}, {"skitter": 8}, {"warden": 2, "grunt": 2}, {"brute": 2}], "par": 210,
		"brief": "The scanners are blind in here. Trust your eyes."},
	{"z": 2, "type": "hold", "name": "Fire Brigade", "way": "go:5/clear:3/hunt:hound/cores:3/main/clear:2", "secs": 105, "waves": [{"drone": 4}, {"grunt": 3, "skitter": 3}, {"warden": 2}, {"brute": 1, "grunt": 2}], "par": 0,
		"brief": "Our crews are putting out the last tank. Keep the machines off their backs."},
	{"z": 2, "type": "clear", "name": "Ash Storm", "way": "cores:4/go:5/escort:147/run:5/clear:2/main", "waves": [{"drone": 6}, {"grunt": 4, "lancer": 1}, {"warden": 2, "skitter": 4}, {"brute": 2, "drone": 2}], "par": 230,
		"brief": "They wait until nobody can see the sky. Then they come all at once."},
	{"z": 2, "type": "cores", "name": "Chimney Row", "way": "go:6/clear:3/hunt:ace/main/hold:55/run:5", "cores": 6, "waves": [{"turret": 6, "warden": 1}, {"lancer": 2, "drone": 3}, {"grunt": 4, "skitter": 3}], "par": 230,
		"brief": "Six Reactors under six chimneys. Make them cough."},
	{"z": 2, "type": "boss", "name": "The Furnace", "way": "go:5/clear:3/cores:4/hold:60/run:5/main", "boss": "furnace", "waves": [{"furnace": 1}], "par": 190,
		"brief": "It burns everything near it. Keep moving, keep your distance."},
	{"z": 2, "type": "clear", "name": "Slag Field", "way": "go:6/cores:4/main/hold:60/run:6/clear:2", "n": 4,
		"brief": "The ground is still soft. So are they, if you hit them hard enough."},
	{"z": 2, "type": "hold", "name": "Cooling Tower", "way": "go:5/clear:3/cores:4/hunt:hound/main/run:5", "n": 110,
		"brief": "Our people are hiding in the tower. Stand in the door."},
	{"z": 2, "type": "go", "name": "Pipeline", "way": "clear:3/main/cores:4/escort:152/run:5/hunt:ace", "n": 8,
		"brief": "Follow the big pipe. Where it ends, their fuel begins."},
	{"z": 2, "type": "cores", "name": "Black Gold", "way": "go:6/clear:3/hold:60/main/hunt:ace/run:6", "n": 6,
		"brief": "They are pumping up the last oil on Earth. Leave it in the ground."},
	{"z": 2, "type": "boss", "name": "Red Squadron", "way": "go:6/clear:3/cores:5/hold:60/run:6/main", "boss": "ace", "waves": [{"ace": 1}, {"ace": 2}], "par": 220,
		"brief": "Three Aces in the same paint. They have come for you by name."},
	{"z": 3, "type": "clear", "name": "White Silence", "way": "go:6/main/cores:4/hold:60/run:5/hunt:hound", "waves": [{"lancer": 3}, {"skitter": 7}, {"brute": 2}, {"warden": 2, "lancer": 2}], "par": 200,
		"brief": "The last army froze right here. Their machines did not."},
	{"z": 3, "type": "run", "name": "Thin Ice", "way": "clear:3/cores:4/hold:60/main/go:5/clear:2", "points": 6, "secs": 175, "waves": [{"drone": 4}, {"skitter": 6}, {"lancer": 2}, {"warden": 2}, {"brute": 1, "drone": 3}], "par": 130,
		"brief": "The lake holds one suit, if it keeps moving. Six lights to the other side."},
	{"z": 3, "type": "cores", "name": "Cold Storage", "way": "go:6/clear:3/run:5/main/hunt:ace/escort:157", "cores": 5, "waves": [{"turret": 5, "lancer": 2}, {"warden": 2, "drone": 2}, {"skitter": 8}], "par": 210,
		"brief": "They keep spare Reactors on ice. Warm them up."},
	{"z": 3, "type": "hold", "name": "Snowed In", "way": "run:6/clear:3/cores:4/go:5/main/clear:3", "secs": 100, "waves": [{"grunt": 4}, {"lancer": 2, "drone": 2}, {"brute": 1, "grunt": 2}, {"warden": 2}], "par": 0,
		"brief": "The doctor needs two hands and a hundred quiet seconds. You are the quiet."},
	{"z": 3, "type": "hunt", "name": "Twin Aces", "way": "go:6/clear:3/hold:60/cores:4/run:5/main", "boss": "ace", "waves": [{"ace": 2}], "par": 150,
		"brief": "The Ace has a brother. Take them one at a time, if they let you."},
	{"z": 3, "type": "clear", "name": "Avalanche", "way": "go:6/hold:60/cores:4/main/run:6/hunt:smelter", "waves": [{"skitter": 8}, {"brute": 2}, {"grunt": 4, "lancer": 2}, {"brute": 2, "warden": 1}], "par": 230,
		"brief": "They come down the mountain, and they do not stop for walls."},
	{"z": 3, "type": "run", "name": "Night Mail", "way": "clear:3/go:5/hold:60/cores:4/clear:2/main", "points": 6, "secs": 175, "waves": [{"skitter": 6}, {"warden": 2}, {"drone": 5}, {"lancer": 2, "grunt": 2}, {"brute": 1, "skitter": 4}], "par": 135,
		"brief": "Somebody wrote letters to the last army. Bring them to every camp."},
	{"z": 3, "type": "hold", "name": "The Gate", "way": "go:6/clear:3/cores:5/hunt:hound/main/run:6", "secs": 120, "waves": [{"grunt": 3, "drone": 2}, {"brute": 1, "skitter": 4}, {"lancer": 2}, {"warden": 2, "drone": 2}], "par": 0,
		"brief": "Our engineers need two minutes to open the mountain gate. Buy them."},
	{"z": 3, "type": "clear", "name": "Frozen Column", "way": "run:6/cores:4/hold:65/go:5/hunt:ace/main", "waves": [{"warden": 3}, {"lancer": 3, "drone": 2}, {"brute": 2, "grunt": 2}, {"warden": 2, "lancer": 2, "skitter": 3}], "par": 250,
		"brief": "Forty machines in a row, asleep. You just woke up the front ones."},
	{"z": 3, "type": "boss", "name": "White Widow", "way": "go:6/clear:3/cores:5/run:6/hold:60/main", "boss": "widow", "waves": [{"widow": 1}], "par": 200,
		"brief": "She nests in the ice. Shoot her legs and she slows down."},
	{"z": 3, "type": "clear", "name": "Whiteout", "way": "run:6/cores:5/main/hold:65/go:6/hunt:ace", "n": 5,
		"brief": "Snow in every direction. Shoot at what moves."},
	{"z": 3, "type": "hold", "name": "Radio Silence", "way": "go:6/clear:3/cores:5/hunt:hound/main/clear:3", "n": 120,
		"brief": "A voice from the south, the first in years. Keep the Beacon up until it answers."},
	{"z": 3, "type": "go", "name": "The Long March", "way": "clear:3/main/escort:167/cores:5/run:6/clear:3", "n": 9,
		"brief": "The last army walked this road and never arrived. Finish it for them."},
	{"z": 3, "type": "cores", "name": "Frozen Hearts", "way": "go:6/clear:3/hunt:smelter/main/hold:65/run:6", "n": 7,
		"brief": "Their hearts are frozen, not dead. Break them before they thaw."},
	{"z": 3, "type": "boss", "name": "Widow's Nest", "way": "go:7/clear:3/cores:5/hold:65/run:6/main", "boss": "widow", "waves": [{"hound": 2}, {"widow": 1}], "par": 300,
		"brief": "She has a new nest and two Hounds at the door. She is home."},
	{"z": 4, "type": "clear", "name": "Assembly Line", "way": "go:6/cores:4/main/hold:65/run:6/hunt:smelter/clear:2", "waves": [{"grunt": 5}, {"warden": 2, "drone": 4}, {"brute": 2, "lancer": 1}, {"skitter": 8}, {"brute": 2, "warden": 1, "lancer": 1}], "par": 240,
		"brief": "This is where they are born. New ones come off the line every minute."},
	{"z": 4, "type": "cores", "name": "Power Down", "way": "clear:3/go:6/hunt:hound/main/hold:65/run:6/clear:3", "cores": 6, "waves": [{"turret": 6, "brute": 1}, {"warden": 2, "drone": 3}, {"lancer": 2, "skitter": 4}], "par": 230,
		"brief": "Six Reactors keep the Foundry alive. You are the off switch."},
	{"z": 4, "type": "run", "name": "Conveyor", "way": "go:6/clear:3/cores:5/escort:172/main/hunt:ace/clear:3", "points": 7, "secs": 185, "waves": [{"skitter": 6}, {"grunt": 4, "drone": 2}, {"warden": 2}, {"brute": 1, "lancer": 1}, {"drone": 6}, {"brute": 2}], "par": 150,
		"brief": "Seven doors, and they all close in three minutes. Be on the right side."},
	{"z": 4, "type": "clear", "name": "Quality Control", "way": "run:6/cores:5/go:6/hold:65/clear:2/main/hunt:smelter", "waves": [{"lancer": 3, "drone": 3}, {"warden": 3, "grunt": 2}, {"brute": 3}, {"ace": 1, "drone": 3}], "par": 260,
		"brief": "These ones passed every test. You are the next one."},
	{"z": 4, "type": "boss", "name": "The Bulwark", "way": "go:6/clear:3/cores:5/hold:65/run:6/clear:3/main", "boss": "bulwark", "waves": [{"bulwark": 1}], "par": 210,
		"brief": "A wall that walks. Break the shield, or get behind it."},
	{"z": 4, "type": "hold", "name": "Overtime", "way": "clear:3/go:6/cores:5/hunt:ace/main/clear:3/run:6", "secs": 125, "waves": [{"brute": 1, "drone": 3}, {"warden": 2, "grunt": 2}, {"lancer": 3}, {"skitter": 8}], "par": 0,
		"brief": "We are copying their plans. All of them. It takes as long as it takes."},
	{"z": 4, "type": "cores", "name": "Seven Hearts", "way": "go:7/clear:3/hold:70/run:6/main/hunt:smelter/clear:3", "cores": 7, "waves": [{"turret": 7, "warden": 1}, {"brute": 2, "drone": 2}, {"lancer": 2, "warden": 2}], "par": 260,
		"brief": "The Foreman has seven spare hearts. Leave it with one."},
	{"z": 4, "type": "clear", "name": "Last Shift Out", "way": "go:6/cores:5/escort:177/hunt:hound/run:6/clear:2/main", "waves": [{"skitter": 9}, {"brute": 2, "lancer": 2}, {"warden": 3, "drone": 4}, {"brute": 3, "grunt": 2}, {"ace": 1, "warden": 2}], "par": 320,
		"brief": "Everything that can still walk is walking at you."},
	{"z": 4, "type": "hold", "name": "No Way Back", "way": "go:7/clear:3/cores:5/hunt:ace/clear:3/main/run:7", "secs": 130, "waves": [{"brute": 1, "grunt": 3}, {"skitter": 7}, {"warden": 2, "lancer": 1}, {"ace": 1}], "par": 0,
		"brief": "The charge is planted. Guard it until it is ready. After that, run."},
	{"z": 4, "type": "boss", "name": "The Foreman", "way": "go:7/clear:3/cores:6/hold:70/hunt:smelter/run:6/main", "boss": "foreman", "waves": [{"foreman": 1}], "par": 260,
		"brief": "It gave the order, forty years ago, and nobody told it to stop. Tell it."},
	{"z": 4, "type": "clear", "name": "Aftershock", "way": "go:7/cores:5/main/hold:70/run:7/hunt:ace/clear:2", "n": 5,
		"brief": "The Foreman is gone. Somebody forgot to tell the machines."},
	{"z": 4, "type": "hold", "name": "Open Doors", "way": "clear:3/go:6/cores:5/hunt:smelter/main/run:6/clear:3", "n": 130,
		"brief": "Prisoners are coming up from the lower halls. Hold the gate for every one of them."},
	{"z": 4, "type": "go", "name": "The Way Down", "way": "clear:3/main/cores:6/escort:182/hunt:hound/run:7/clear:3", "n": 10,
		"brief": "Behind the Foundry stands another Foundry. Follow the lights."},
	{"z": 4, "type": "cores", "name": "Master Switch", "way": "go:7/clear:3/hold:70/hunt:ace/main/run:7/clear:3", "n": 8,
		"brief": "Eight Reactors, one switch. It was built so that nobody could reach it."},
	{"z": 4, "type": "boss", "name": "The Rust Parade", "way": "go:7/clear:3/cores:6/hold:70/run:7/main", "boss": "foreman", "waves": [{"king": 1}, {"claw": 1}, {"furnace": 1}, {"widow": 1}, {"foreman": 1}], "par": 800,
		"brief": "It has rebuilt them all for one last walk. End it, pilot."},
]
const PER_PLACE := 15
const BOSS_EVERY := 5

const SCRAP := 0.07                     # XP a robot leaves behind, as a share of its points: in the campaign
const SCRAP_SURVIVAL := 0.25

const LEVELS := ["Easy", "Normal", "Hard"]
const HURT := [0.55, 1.0, 1.5]          # what a hit on you costs, by difficulty
const TOUGH := [0.8, 1.0, 1.25]         # how much they can take
const SHOOTERS := [2, 3, 5]             # how many may fire at you at a time

static func weapon(id: String) -> Dictionary:
	for w in WEAPONS:
		if w.id == id:
			return w
	return WEAPONS[0]

## What an arm can carry: everything, its own side first.
static func arm(side: String) -> Array:
	return WEAPONS.filter(func(w): return w.side == side) + WEAPONS.filter(func(w): return w.side != side)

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

## The name a mission has in the save file: the first ten of a place keep the number they had when a place had ten.
static func key(i: int) -> String:
	var z := i / PER_PLACE
	var k := i % PER_PLACE
	return str(z * 10 + k) if k < 10 else "%d_%d" % [z, k]

## The objectives of mission i in order, always the same: [{type, waves, points / secs / cores, par}].
static func goals(i: int) -> Array:
	var m: Dictionary = MISSIONS[i]
	var out := []
	var rng := RandomNumberGenerator.new()
	for w in str(m.way).split("/"):
		rng.seed = 7919 * i + out.size() * 31 + 5
		var g := {}
		if w != "main":
			g = _goal(w.get_slice(":", 0), w.get_slice(":", 1), i, rng)
		elif m.has("n"):
			g = _goal(m.type, str(m.n), i, rng)
		else:
			for k in ["type", "waves", "points", "secs", "cores"]:
				if m.has(k):
					g[k] = m[k]
			g["par"] = int(m.par) if int(m.par) > 0 else int(m.get("secs", 60)) + 5
			if i > 4 and not m.has("boss"):           # one of the special ones joins each later wave
				g.waves = g.waves.duplicate(true)
				for k in g.waves.size():                 # and some of the plain ones make room for the newer machines
					for plain in {"skitter": ["mite", "hopper", "digger"], "grunt": ["jet", "hopper"], "drone": ["jet"]}.keys() if rng.randf() < 0.6 else []:
						if int(g.waves[k].get(plain, 0)) < 2:
							continue
						var may: Array = {"skitter": ["mite", "hopper", "digger"], "grunt": ["jet", "hopper"], "drone": ["jet"]}[plain].filter(func(q): return FROM[q] <= i)
						if may.is_empty() or m.name in ["Buzzard Season"]:
							continue
						var pick: String = may[rng.randi() % may.size()]
						var give := mini(int(g.waves[k][plain]), clampi(roundi(COST[pick] / COST[plain]), 1, 3))
						g.waves[k][plain] -= give
						if g.waves[k][plain] <= 0:
							g.waves[k].erase(plain)
						g.waves[k][pick] = int(g.waves[k].get(pick, 0)) + 1
						break
				for k in range(1, g.waves.size()):
					var h := helper(i, 9.0, rng)
					if h != "":
						g.waves[k][h] = int(g.waves[k].get(h, 0)) + 1
		out.append(g)
	return out

## In these missions you begin outside the city wall and choose where you go in.
const WAYS_IN := [
	{"id": "gate", "name": "Main gate", "guard": "Heavy guard", "gift": "Ammo and repairs inside"},
	{"id": "side", "name": "Side street", "guard": "One marksman", "gift": "Nothing to pick up"},
	{"id": "breach", "name": "Hole in the wall", "guard": "A swarm of small ones", "gift": "Ammo inside"},
]
static func sneak(i: int) -> bool:
	if i < 0 or i in NIGHT or not (i % PER_PLACE in [2, 5, 6, 8, 11, 12]):
		return false
	var first := str(MISSIONS[i].way).get_slice("/", 0).get_slice(":", 0)
	return (first if first != "main" else str(MISSIONS[i].type)) in ["clear", "cores", "go"]

## Who stands at way in k of mission i.
static func guards(i: int, k: int) -> Dictionary:
	var z := i / PER_PLACE
	match k:
		0:
			return {"turret": 2, "grunt": 2 + z / 2}
		1:
			return {"sniper": 1} if i >= HELPERS_FROM.sniper else {"grunt": 1}
	return {"mite": 5 + z}

static func _goal(type: String, what: String, i: int, rng: RandomNumberGenerator) -> Dictionary:
	var n := int(what)
	var g := {"type": type, "waves": []}
	match type:
		"clear":
			for k in n:
				g.waves.append(squad(i, 1.0 + 0.15 * k, rng))
			g["par"] = 15 + 38 * n
		"hold":
			g["secs"] = n
			for k in 4:
				g.waves.append(squad(i, 0.9, rng))
			g["par"] = n + 5
		"cores":
			g["cores"] = n
			var first := squad(i, 0.5, rng)
			first["turret"] = n
			g.waves = [first, squad(i, 0.9, rng), squad(i, 0.9, rng)]
			g["par"] = 45 + 33 * n
		"run", "go":
			g["points"] = n
			for k in n:
				g.waves.append(squad(i, 0.75, rng))
			if type == "run":
				g["secs"] = 25 + 28 * n
			g["par"] = 10 + (21 if type == "run" else 26) * n
		"escort":
			g["metres"] = n
			for k in 4:
				g.waves.append(squad(i, 0.8, rng))
			g["par"] = 20 + int(n / 2.6)
		"hunt":
			g.waves = [{what: 1}]
			g["par"] = 90
	return g

const COST := {"skitter": 0.7, "roller": 0.8, "mite": 0.9, "grunt": 1.2, "drone": 1.0, "hopper": 1.6, "jet": 1.8, "lancer": 2.0, "ghost": 2.2, "warden": 2.4, "digger": 2.6, "tank": 3.4, "brute": 4.0}
const FROM := {"skitter": 0, "grunt": 0, "mite": 1, "drone": 2, "roller": 3, "brute": 7, "hopper": 8, "tank": 10, "jet": 13, "lancer": 15, "digger": 24, "warden": 30, "ghost": 31}
const PACK := {"mite": 3}               # so many come for one
const SWARM := 2                        # never more than so many packs in a wave
## Who can lead: a captain is bigger, wears a golden crest, and the others shoot faster while it stands.
const LEADERS := ["grunt", "skitter", "hopper", "jet", "lancer", "warden", "brute", "tank", "hurler"]
## Robots that make the others worse: never more than two of them in a wave.
const HELPERS := {"wreck": 1.4, "sniper": 1.6, "welder": 1.6, "coil": 1.9, "static": 2.0, "howitzer": 2.2, "bomber": 2.4, "umbrella": 2.4, "hurler": 3.2, "hive": 3.2}
const HELPERS_FROM := {"sniper": 5, "wreck": 6, "howitzer": 11, "bomber": 17, "coil": 19, "welder": 21, "hurler": 22, "hive": 28, "static": 32, "umbrella": 35}

static func helper(i: int, left: float, rng: RandomNumberGenerator) -> String:
	var can := HELPERS.keys().filter(func(q): return HELPERS_FROM[q] <= i and HELPERS[q] <= left)
	return can[rng.randi() % can.size()] if not can.is_empty() else ""

## One wave that fits mission i: two kinds of fighters at most, so that each wave has a face, and often one or two that help
## them. k = how strong.
static func squad(i: int, k: float, rng: RandomNumberGenerator) -> Dictionary:
	var z := i / PER_PLACE
	var left := (2.4 + 1.4 * z + 0.14 * (i % PER_PLACE)) * k
	var w := {}
	for n in 2:
		var h := helper(i, left * 0.55, rng) if rng.randf() < 0.55 else ""
		if h != "":
			w[h] = int(w.get(h, 0)) + 1
			left -= HELPERS[h] * 0.8
	var can := COST.keys().filter(func(q): return FROM[q] <= i and COST[q] <= left)
	if can.is_empty():
		can = ["skitter"]
	var a: String = can[rng.randi() % can.size()]
	var b: String = can[rng.randi() % can.size()]
	if a == b:                                       # two faces when there are two
		b = can[rng.randi() % can.size()]
	var total := 0
	while left > 0.3 and total < 8:
		var q: String = a if total % 2 == 0 else b
		if q == "mite" and int(w.get("mite", 0)) >= SWARM:
			q = b if q == a and b != "mite" else ("skitter" if a == "mite" else a)
		if COST[q] > left + 0.5:
			q = a if COST[a] < COST[b] else b
			if COST[q] > left + 0.5:
				break
		w[q] = int(w.get(q, 0)) + 1
		left -= COST[q]
		total += 1
	if total == 0:
		w["skitter"] = 2
	return w

## Seconds for the time star of mission i; 0 = its third star is for the Beacon.
static func par(i: int) -> int:
	if MISSIONS[i].type == "hold":
		return 0
	var n := 0
	for g in goals(i):
		n += int(g.par) + 4 + (22 if g.type == "cores" else 0)
	n += 45 if sneak(i) else 0
	return n

## What is written over a robot. (Look for this one, not for ROBOTS[..].name, wherever players read it.)
static func title(r: Dictionary) -> String:
	var n := str(TranslationServer.translate(ROBOTS[r.kind].name))
	return str(TranslationServer.translate("%s Captain")) % n if r.get("cap", false) else n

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
	var from := {"skitter": 0, "grunt": 1, "drone": 2, "roller": 2, "lancer": 3, "warden": 5, "brute": 6, "tank": 7, "ghost": 8, "mite": 1, "hopper": 4, "jet": 5, "digger": 7}
	var late := {"sniper": 3, "howitzer": 5, "bomber": 6, "welder": 7, "static": 9, "umbrella": 10, "wreck": 2, "coil": 5, "hurler": 7, "hive": 8}
	for k in 2:
		var may := late.keys().filter(func(q): return late[q] <= n)
		if not may.is_empty() and rng.randf() < 0.6:
			var h: String = may[rng.randi() % may.size()]
			w[h] = int(w.get(h, 0)) + 1
			left -= HELPERS[h]
	var total := 0
	while left > 0.0 and total < 9:
		var can := COST.keys().filter(func(k): return from[k] <= n)
		var k: String = can[rng.randi() % can.size()]
		if k == "mite" and int(w.get(k, 0)) >= SWARM:
			k = "skitter"
		w[k] = int(w.get(k, 0)) + 1
		left -= COST[k]
		total += 1
	return w

# ---------- the suit ----------

static func frame(id: String) -> Dictionary:
	for f in FRAMES:
		if f.id == id:
			return f
	return {}

static func frames(slot: String) -> Array:
	return FRAMES.filter(func(f): return f.slot == slot)

static func drone(id: String) -> Dictionary:
	for d in DRONES:
		if d.id == id:
			return d
	return DRONES[0]

static func chip(id: String) -> Dictionary:
	for c in CHIPS:
		if c.id == id:
			return c
	return {}

## The chip hidden in mission i.
static func chip_of(i: int) -> Dictionary:
	return CHIPS[i % CHIPS.size()]

## What a suit weighs, and what its legs carry. build = {head, torso, back, legs}, two weapon ids.
static func weight(build: Dictionary, arms: Array, kit: Dictionary = {}) -> int:
	var n := 0
	for u in UPGRADES:
		n += int(u.kg) * int(kit.get(u.id, 0))
	for s in SLOTS:
		n += int(frame(str(build[s])).kg)
	for a in arms:
		n += int(weapon(str(a)).kg)
	return n

## How the weight changes the walk: a light suit is a little faster, an overloaded one a lot slower.
static func pace(build: Dictionary, arms: Array, kit: Dictionary = {}) -> float:
	var k := weight(build, arms, kit) / carries(build, kit)
	return clampf(1.0 + (0.76 - k) * 0.22 if k <= 1.0 else 0.947 - (k - 1.0) * 1.1, 0.5, 1.12) * (1.0 + float(frame(str(build.legs)).get("speed", 0.0)))

static func carries(build: Dictionary, kit: Dictionary = {}) -> float:
	return float(frame(str(build.legs)).load) + 8.0 * int(kit.get("engine", 0))

const STATS := ["armor", "shield", "speed", "jump", "cool", "ammo", "steady", "jet", "run", "charge", "limb", "force", "wreck", "warhead", "bay", "xp", "gel", "sight", "ram"]

## The kit as numbers: the parts of the build, the chips ({stat: how much}) and the bought steps, added up. (The speed of the
## legs is in pace().)
static func suit(kit: Dictionary) -> Dictionary:
	var out := {}
	for k in STATS:
		out[k] = 0.0
	for s in SLOTS:
		var f := frame(str(kit.build[s]))
		for k in STATS:
			if k != "speed" or s != "legs":
				out[k] += float(f.get(k, 0.0))
	if kit.get("chips") is Dictionary:
		for k in kit.chips:
			if out.has(k):
				out[k] += float(kit.chips[k])
	for u in UPGRADES:
		for k in u.gives:
			if out.has(k):
				out[k] += float(u.gives[k]) * int(kit.get(u.id, 0))
	return out

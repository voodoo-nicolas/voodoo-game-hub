extends RefCounted

## The Runner 2's walkable places as small text maps (runner2_walk.gd builds them in 3D from the sci-fi
## kits). One letter = one 4 m cell; row 0 is the far (north) side, the camera looks north.
##   #  wall / outside     .  floor     @  where the captain stands on entering
##   other letters: floor + what LEGEND says (a prop, somebody, something to use, an enemy, a light).
## A legend entry: "prop" model name, "size" metres (its longest side; "tall" = fit by height instead),
## "use" the id the game gets when the captain uses it, "need" a port service that must exist (else the
## cell is plain floor), "npc" a Terran standing there, "turn" degrees, "light" a lamp colour,
## "enemy" kind (fights only), "block" false = can be walked through.

const SHIP := {
	"floor": "Platform_DarkPlates", "walls": ["WallAstra_Straight", "WallAstra_Straight", "WallAstra_Straight_Window"],
	"glow": Color(0.45, 0.75, 1.0),
	"map": [
		"###########",
		"####H.N####",
		"###.....###",
		"###C...l###",
		"####...####",
		"##.......##",
		"##B.....K##",
		"##.......##",
		"####...####",
		"#c.......b#",
		"#c...@...A#",
		"#G..c.c..b#",
		"###########",
	],
	"legend": {
		"H": {"prop": "Prop_Computer", "size": 2.2, "use": "helm", "light": Color(0.3, 0.8, 1.0)},
		"N": {"prop": "Ess_Prop_Chair", "size": 1.3, "block": false},
		"C": {"prop": "Prop_AccessPoint", "size": 1.6, "use": "computer", "light": Color(0.4, 1.0, 0.7)},
		"l": {"prop": "Prop_Light_Floor", "size": 1.0, "light": Color(1.0, 0.85, 0.6)},
		"B": {"prop": "Ess_Prop_Locker", "size": 2.2, "tall": true, "use": "crew"},
		"K": {"prop": "Ess_Prop_Desk_L", "size": 2.6, "use": "captain", "light": Color(1.0, 0.8, 0.5)},
		"c": {"prop": "Ess_Prop_Crate_Large", "size": 2.4},
		"b": {"prop": "Prop_Barrel_Large", "size": 1.6},
		"G": {"prop": "Ess_Prop_Crate_Tarp", "size": 2.6, "use": "hold", "light": Color(1.0, 0.7, 0.3)},
		"A": {"prop": "Door_Frame_Square", "size": 3.6, "use": "airlock", "turn": 90.0, "block": false, "light": Color(0.3, 1.0, 0.5)},
	},
}

const PORT := {
	"floor": "Platform_Metal", "walls": ["WallBand_Straight", "WallAstra_Straight_Window", "WallBand_Straight", "WallAstra_Straight"],
	"glow": Color(1.0, 0.82, 0.6),
	"map": [
		"#################",
		"#M...J...F...O..#",
		"#...............#",
		"#..p....t....p..#",
		"#...............#",
		"#L......@.....Y.#",
		"#...............#",
		"#D..p...R...p..W#",
		"#...c..rSr..b...#",
		"#################",
	],
	"legend": {
		"M": {"prop": "Ess_Prop_Shelves_WideTall", "size": 2.8, "use": "market", "need": "market", "npc": "Casual_Female", "light": Color(0.3, 0.8, 1.0)},
		"J": {"prop": "Prop_AccessPoint", "size": 1.8, "use": "jobs", "light": Color(1.0, 0.75, 0.2)},
		"F": {"prop": "Ess_Prop_Desk_Medium", "size": 2.2, "use": "fixer", "need": "fixer", "npc": "Suit_Male", "light": Color(0.9, 0.3, 0.9)},
		"O": {"prop": "Ess_Prop_Desk_L", "size": 2.6, "use": "office", "need": "office", "npc": "BlueSoldier_Female", "light": Color(0.5, 0.7, 1.0)},
		"Y": {"prop": "Prop_Computer", "size": 2.2, "use": "shipyard", "need": "shipyard", "npc": "Worker_Male", "light": Color(1.0, 0.6, 0.2), "turn": -90.0},
		"L": {"prop": "Ess_Prop_Locker", "size": 2.2, "tall": true, "use": "laundry", "need": "front", "npc": "Casual2_Male", "light": Color(0.4, 1.0, 0.6), "turn": 90.0},
		"W": {"prop": "Ess_Prop_Chest", "size": 1.6, "use": "kessel", "need": "collector", "npc": "OldClassy_Male", "light": Color(1.0, 0.85, 0.3), "turn": -90.0},
		"D": {"prop": "Ess_Prop_Desk_Medium", "size": 2.2, "use": "desk", "npc": "Worker_Female", "light": Color(0.4, 0.9, 1.0), "turn": 90.0},
		"t": {"prop": "Ess_Prop_SatelliteDish", "size": 2.4, "use": "crew_hire", "need": "_crew", "npc": "Casual_Male"},
		"R": {"prop": "Door_Frame_Square", "size": 3.8, "use": "ship", "block": false, "light": Color(0.3, 1.0, 0.5)},
		"S": {"prop": "@ship", "size": 9.0, "block": true},
		"r": {"prop": "Prop_Rail_4", "size": 3.0},
		"p": {"prop": "Column_Astra", "size": 4.2, "tall": true},
		"c": {"prop": "Ess_Prop_Crate_Large", "size": 2.4},
		"b": {"prop": "Prop_Barrel_Large", "size": 1.6},
	},
}

## ---------------------------------------------------------------- ports, one per world
## A port = a floor plan (PORT_PLANS) + a look (LOOKS, mostly one per faction) + the world's own planet
## in the sky. All plans use PORT's legend letters; a service the world lacks is plain floor, and the
## counters turn to face the room by themselves (port() below). WORLD_PORT: world id -> [plan, look].
const PORT_PLANS := {
	"hall": [
		"#################",
		"#M...J...F...O..#",
		"#...............#",
		"#..p....t....p..#",
		"#...............#",
		"#L......@.....Y.#",
		"#...............#",
		"#D..p...R...p..W#",
		"#...c..rSr..b...#",
		"#################",
	],
	# a concourse round a central core
	"ring": [
		"###################",
		"#M....J.....F....O#",
		"#........t........#",
		"#..p...#####...p..#",
		"#L.....#####.....Y#",
		"#......#####......#",
		"#..p.@.........p..#",
		"#D...............W#",
		"#...c....R....b...#",
		"#.......rSr.......#",
		"###################",
	],
	# one long market street
	"street": [
		"#######################",
		"#M..J..F..O..t..Y....W#",
		"#.....................#",
		"#.c..p....b...p...c...#",
		"#L......@.R...........#",
		"#D.......rSr......b...#",
		"#######################",
	],
	# a yard that grew without a plan
	"yard": [
		"#################",
		"###M...J....#####",
		"###.........#####",
		"#F....p.....t..O#",
		"#...............#",
		"#..c.b....p....Y#",
		"#L..........@...#",
		"#D...c..R..b...W#",
		"#......rSr......#",
		"#################",
	],
	# a keep: the court at the far end, wings left and right
	"citadel": [
		"###################",
		"######J..O..F######",
		"######.......######",
		"#M...#.......#...Y#",
		"#....p.......p....#",
		"#....@............#",
		"#L...p.......p...W#",
		"#D.......R....t...#",
		"#...c...rSr...b...#",
		"###################",
	],
	# a tall narrow spire deck
	"spire": [
		"###########",
		"#J...O...F#",
		"#.........#",
		"#M..p.p..Y#",
		"#......@..#",
		"#L.......W#",
		"#.........#",
		"#D..tR....#",
		"#...rSr.b.#",
		"###########",
	],
	# an outpost: one room and a landing pad
	"camp": [
		"#############",
		"#M..J..F..Y.#",
		"#........@..#",
		"#L.c.....b.W#",
		"#D....R....t#",
		"#.c..rSr..O.#",
		"#############",
	],
}

## A look: floor, walls (cycled), "glow" lamp colour, "sun" colour, "dark", "lamp" strength, the scenery
## models for the plan's c / b / p letters, and who walks about ("crowd", "folk" = how many).
## Robot and Alien_Helmet in a crowd are STAND-INS until the Synthari and Sskarn have models of their own.
const LOOKS := {
	"concord": {"floor": "Platform_Metal", "walls": ["WallBand_Straight", "WallAstra_Straight_Window", "WallBand_Straight", "WallAstra_Straight"],
		"glow": Color(1.0, 0.86, 0.66), "sun": Color(1.0, 0.96, 0.9), "c": ["Ess_Prop_Crate_Large", 2.4], "b": ["Prop_Barrel_Large", 1.6], "p": ["Column_Astra", 4.2],
		"crowd": ["Casual_Male", "Casual2_Female", "Worker_Male", "Suit_Female", "Doctor_Male_Young", "BlueSoldier_Male"], "folk": 5},
	"meridian": {"floor": "Platform_DarkPlates", "walls": ["WallAstra_Straight_Flat", "WallWindow_Straight", "WallAstra_Straight_Flat"],
		"glow": Color(1.0, 0.25, 0.75), "sun": Color(0.55, 0.65, 1.0), "dark": true, "lamp": 2.3, "c": ["Prop_Crate4", 2.0], "b": ["Prop_Light_Floor", 1.2], "p": ["Column_Round", 4.2],
		"crowd": ["Suit_Male", "Suit_Female", "OldClassy_Male", "Casual2_Male", "Casual_Female", "Soldier_Male"], "folk": 6},
	"verdant": {"floor": "Platform_Simple", "walls": ["WallWindow_Straight", "WallAstra_Straight_Window", "WallWindow_Straight", "WallBand_Straight"],
		"glow": Color(0.62, 1.0, 0.45), "sun": Color(1.0, 0.93, 0.7), "c": ["Pickup_Jar", 1.5], "b": ["Prop_ItemHolder", 1.6], "p": ["Column_Pipes", 4.2],
		"crowd": ["Doctor_Female_Young", "Doctor_Male_Young", "Casual_Female", "Worker_Female", "Casual2_Male"], "folk": 4},
	"aerie": {"floor": "Platform_3Plates", "walls": ["WallWindow_Straight", "WallAstra_Straight_Window"],
		"glow": Color(0.6, 0.85, 1.0), "sun": Color(0.92, 0.97, 1.0), "lamp": 1.9, "c": ["Rover_Round", 2.6], "b": ["Ess_Prop_SatelliteDish", 2.0], "p": ["Column_Simple", 4.2],
		"crowd": ["BlueSoldier_Female", "BlueSoldier_Male", "Casual_Male", "Worker_Female"], "folk": 4},
	"deepcourt": {"floor": "Platform_CenterPlate", "walls": ["WallWindow_Straight", "WallAstra_Straight_Flat", "WallWindow_Straight"],
		"glow": Color(0.2, 0.75, 0.95), "sun": Color(0.45, 0.7, 1.0), "dark": true, "lamp": 2.1, "c": ["Pickup_Sphere", 1.4], "b": ["Prop_Light_Floor", 1.2], "p": ["Column_Round", 4.2],
		"crowd": ["Doctor_Female_Young", "Suit_Female", "Casual2_Female", "BlueSoldier_Male"], "folk": 4},
	"synthesis": {"floor": "Platform_CenterPlate", "walls": ["WallAstra_Straight_Flat", "WallAstra_Straight"],
		"glow": Color(0.7, 0.95, 1.0), "sun": Color(0.95, 0.98, 1.0), "lamp": 2.0, "c": ["Prop_Computer", 2.0], "b": ["Prop_AccessPoint", 1.6], "p": ["Column_Simple", 4.2],
		"crowd": ["Robot", "Robot", "Doctor_Male_Young", "Robot", "Suit_Female"], "folk": 5},
	"sunscale": {"floor": "Platform_X", "walls": ["WallBand_Straight", "WallAstra_Straight_Flat", "WallBand_Straight"],
		"glow": Color(1.0, 0.68, 0.22), "sun": Color(1.0, 0.82, 0.55), "lamp": 2.0, "c": ["Prop_Chest", 1.8], "b": ["Prop_Light_Floor", 1.2], "p": ["Column_Astra", 4.2],
		"crowd": ["Soldier_Male", "Soldier_Female", "BlueSoldier_Male", "Worker_Male"], "folk": 4},
	"veilbound": {"floor": "Platform_DarkPlates", "walls": ["WallAstra_Straight", "WallBand_Straight", "WallAstra_Straight_Flat"],
		"glow": Color(0.66, 0.38, 1.0), "sun": Color(0.6, 0.55, 0.9), "dark": true, "lamp": 2.2, "c": ["Ess_Prop_Crate_Tarp", 2.6], "b": ["Ess_Prop_Chest", 1.5], "p": ["Column_Pipes", 4.2],
		"crowd": ["Casual2_Male", "Casual2_Female", "OldClassy_Male", "Suit_Male", "Casual_Male", "Worker_Female"], "folk": 6},
	"bloom": {"floor": "Platform_Squares", "walls": ["WallAstra_Straight", "WallWindow_Straight"],
		"glow": Color(0.75, 1.0, 0.35), "sun": Color(0.85, 0.7, 0.9), "dark": true, "lamp": 2.0, "c": ["Pickup_Jar", 1.8], "b": ["Prop_Vent_Big", 1.8], "p": ["Column_Pipes", 4.2],
		"crowd": ["Worker_Male", "Worker_Female", "Casual_Female"], "folk": 3},
	"hunt": {"floor": "Platform_3Plates", "walls": ["WallBand_Straight", "WallAstra_Straight"],
		"glow": Color(1.0, 0.32, 0.2), "sun": Color(1.0, 0.7, 0.55), "dark": true, "lamp": 2.1, "c": ["Ess_Prop_Ammo", 1.4], "b": ["Ess_Prop_Barrel1", 1.5], "p": ["Column_Round", 4.2],
		"crowd": ["Alien_Helmet", "Soldier_Male", "Alien_Helmet", "Soldier_Female", "Worker_Male"], "folk": 5},
	"ashscale": {"floor": "Platform_X", "walls": ["WallAstra_Straight_Flat", "WallBand_Straight"],
		"glow": Color(1.0, 0.42, 0.12), "sun": Color(1.0, 0.6, 0.4), "dark": true, "lamp": 2.3, "c": ["Ess_Prop_Ammo", 1.4], "b": ["Prop_Barrel_Large", 1.6], "p": ["Column_Astra", 4.2],
		"crowd": ["Soldier_Male", "Soldier_Female", "Soldier_Male", "Worker_Male"], "folk": 4},
	"scrap": {"floor": "Platform_Squares", "walls": ["WallAstra_Straight", "WallBand_Straight", "WallAstra_Straight"],
		"glow": Color(1.0, 0.7, 0.3), "sun": Color(0.9, 0.8, 0.7), "dark": true, "lamp": 1.8, "c": ["Prop_Crate3", 2.2], "b": ["Rover_2", 2.8], "p": ["Column_Pipes", 4.2],
		"crowd": ["Worker_Male", "Worker_Female", "Casual2_Male", "Soldier_Female"], "folk": 3},
	"pirate": {"floor": "Platform_DarkPlates", "walls": ["WallBand_Straight", "WallAstra_Straight_Window", "WallBand_Straight"],
		"glow": Color(1.0, 0.36, 0.16), "sun": Color(1.0, 0.62, 0.4), "dark": true, "lamp": 2.2, "c": ["Ess_Prop_Crate_Tarp", 2.6], "b": ["Ess_Prop_Barrel1", 1.5], "p": ["Column_Round", 4.2],
		"crowd": ["Casual2_Male", "Soldier_Female", "Casual_Male", "Worker_Male", "Casual2_Female", "Soldier_Male"], "folk": 6},
	"hollow": {"floor": "Platform_CenterPlate", "walls": ["WallAstra_Straight_Flat"],
		"glow": Color(0.72, 0.6, 1.0), "sun": Color(0.6, 0.6, 0.85), "dark": true, "lamp": 1.7, "c": ["Pickup_Sphere", 1.6], "b": ["Prop_AccessPoint", 1.6], "p": ["Column_Simple", 4.2],
		"crowd": ["Worker_Male", "Robot"], "folk": 2},
}

const WORLD_PORT := {
	"cradle_station": ["hall", "concord"], "scrapyard_gamma": ["yard", "scrap"], "frostline": ["camp", "concord"],
	"port_vermillion": ["street", "pirate"], "brass_garden": ["ring", "verdant"],
	"aerie_spire": ["spire", "aerie"], "chorus_nebula": ["camp", "deepcourt"], "abyssal_reef": ["ring", "deepcourt"],
	"sunken_orbital": ["yard", "concord"], "halcyon_core": ["citadel", "synthesis"], "sunspire_citadel": ["citadel", "sunscale"],
	"drift_market": ["street", "veilbound"], "bloomfall": ["yard", "bloom"], "wreck_of_the_starlight": ["camp", "scrap"],
	"meridian_station": ["ring", "meridian"], "the_gilded_rock": ["hall", "veilbound"], "null_point": ["camp", "pirate"],
	"brimstone_reach": ["hall", "hunt"], "the_cinder_fort": ["citadel", "ashscale"],
	"hollow_gate_alpha": ["yard", "hollow"], "architect_ruins": ["camp", "hollow"], "the_ledger_core": ["spire", "hollow"],
}

## The port of a world as a level for the walk view. `view` = the world's planet picture key (it hangs in
## the sky beyond the far wall).
static func port(world: String, view: String = "") -> Dictionary:
	var pick: Array = WORLD_PORT.get(world, ["hall", "concord"])
	var look: Dictionary = LOOKS.get(str(pick[1]), LOOKS.concord)
	var map: Array = PORT_PLANS.get(str(pick[0]), PORT_PLANS.hall)
	var legend: Dictionary = PORT.legend.duplicate(true)
	for ch in ["c", "b", "p"]:
		var m: Array = look[ch]
		legend[ch] = {"prop": m[0], "size": m[1], "tall": ch == "p"}
	# every counter faces the room: turned off the wall it stands against
	for y in map.size():
		var row := str(map[y])
		for x in row.length():
			var ch := row[x]
			if legend.has(ch) and (legend[ch] as Dictionary).has("npc"):
				var west := x == 0 or row[x - 1] == "#"
				var east := x == row.length() - 1 or row[x + 1] == "#"
				var north := y == 0 or str(map[y - 1])[x] == "#"
				legend[ch]["turn"] = 0.0 if north else (90.0 if west else (-90.0 if east else 0.0))
	return {"port": true, "plan": pick[0], "look": pick[1], "map": map, "legend": legend, "floor": look.floor, "walls": look.walls,
		"glow": look.glow, "sun": look.sun, "dark": look.get("dark", false), "lamp": look.get("lamp", 1.6),
		"crowd": look.crowd, "folk": look.folk, "view": view, "seed": float(hash(world) % 1000) / 37.0}

## A raider's crippled ship, boarded after a won dogfight.
const WRECK := {
	"floor": "Platform_Squares", "walls": ["WallAstra_Straight", "WallBand_Straight"],
	"glow": Color(1.0, 0.35, 0.25), "dark": true,
	"map": [
		"#############",
		"#e....#....e#",
		"#..c..#..c..#",
		"#.....d.....#",
		"###.#####.###",
		"#.....x.....#",
		"#.c...h...c.#",
		"#.....@.....#",
		"#############",
	],
	"legend": {
		"e": {"enemy": "robot"},
		"d": {"enemy": "drone"},
		"x": {"enemy": "alien"},
		"c": {"prop": "Ess_Prop_Crate_Large", "size": 2.4},
		"h": {"prop": "Ess_Prop_HealthPack", "size": 0.8, "pickup": "health", "block": false, "light": Color(0.3, 1.0, 0.4)},
	},
}

## A port's cargo deck overrun by scavenger machines (the dock desk's security job).
const DECK := {
	"floor": "Platform_Metal", "walls": ["WallBand_Straight", "WallAstra_Straight"],
	"glow": Color(1.0, 0.6, 0.25), "dark": true,
	"map": [
		"###############",
		"#d.....e.....d#",
		"#..c.......c..#",
		"#..c...x...c..#",
		"#.............#",
		"#e....b.b....e#",
		"#......h......#",
		"#..c...@...c..#",
		"###############",
	],
	"legend": {
		"e": {"enemy": "robot"},
		"d": {"enemy": "drone"},
		"x": {"enemy": "alien"},
		"c": {"prop": "Ess_Prop_Crate_Large", "size": 2.4},
		"b": {"prop": "Prop_Barrel_Large", "size": 1.6},
		"h": {"prop": "Ess_Prop_HealthPack", "size": 0.8, "pickup": "health", "block": false, "light": Color(0.3, 1.0, 0.4)},
	},
}

## What stands at a usable spot: [icon, English name] (the game translates the name).
const USES := {
	"helm": ["🚀", "Helm"], "computer": ["☰", "Ship computer"], "crew": ["🧑‍🚀", "Crew"], "captain": ["⭐", "Captain's desk"],
	"hold": ["📦", "Cargo hold"], "airlock": ["🚪", "Airlock"], "market": ["🛒", "Market"], "jobs": ["❗", "Job board"],
	"fixer": ["🤝", "Fixer"], "office": ["🏛", "Faction office"], "shipyard": ["🔧", "Shipyard"], "laundry": ["🧺", "The laundry"],
	"kessel": ["💰", "Kessel's collector"], "desk": ["⚓", "Port desk"], "crew_hire": ["🧑‍🚀", "Crew for hire"], "ship": ["🚀", "Your ship"],
}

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

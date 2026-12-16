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
		# the armourer: guns and grenades for the fights on foot (every port but the small outposts)
		"g": {"prop": "Ess_Prop_Shelves_WideShort", "size": 2.4, "use": "arms", "npc": "BlueSoldier_Male", "light": Color(1.0, 0.4, 0.3)},
	},
}

## ---------------------------------------------------------------- the ship's decks, one plan per hull
## Small on purpose (owner 2026-12-15): five rooms from bow (north) to stern, joined by one corridor:
## cockpit / sleeping bay (west) and galley (east) / cargo area / engine room. MOTH_DECK is the rented
## skiff; Old Marrow's Runner grows a little with its tier (DECKS[tier - 1]). Letters beside SHIP's:
##   u  a bunk     t  the mess table     k  the galley counter     m  med corner
##   c  a cargo crate (as many show as the hold is full)      E / e  the drive and its side units
##   V  shield generator     W  weapons locker     X  scanner dish     h  the hidden hold's way in
##   s  a special part's station     1-4  a crew member's post
##   p  Debt the cat     f  a fish tank (the Cruiser's galley only)
## ship() below fills them from what is fitted, so the shipyard's parts are things you walk past.
const MOTH_DECK := [
	"#######",
	"##H.N##",
	"###.###",
	"#up@.k#",
	"#BC..K#",
	"###.###",
	"#G.c.A#",
	"#c.E.c#",
	"#######",
]
const DECKS := [
	[
		"#########",
		"###H.N###",
		"##X.1.C##",
		"####.####",
		"#uKp..tk#",
		"#B..@...#",
		"####.####",
		"#c.....V#",
		"#G.c.h.A#",
		"####.####",
		"#W..E..s#",
		"#########",
	],
	[
		"###########",
		"####H.N####",
		"###X.1.C###",
		"#####.#####",
		"#uup#.#t.k#",
		"#B.K..@..2#",
		"#####.#####",
		"#c.c...c.V#",
		"#G.c.h.c.A#",
		"#####.#####",
		"#W.e.E.e.s#",
		"#s........#",
		"###########",
	],
	[
		"#############",
		"#####H.N#####",
		"####X.1.C####",
		"######.######",
		"#uup3#.#t.tk#",
		"#uu..#.#...2#",
		"#B.K...@...m#",
		"######.######",
		"#c.c.....c.V#",
		"#G.c..h..c.A#",
		"#c.c.....c.b#",
		"######.######",
		"#W.e..E..e.s#",
		"#s.........s#",
		"#############",
	],
	[
		"###############",
		"######H.N######",
		"#####X.1.C#####",
		"#######.#######",
		"#uupu#...#tftk#",
		"#uu.u#...#...2#",
		"#B.K.4.@.....m#",
		"#######.#######",
		"#c.c.c...c.c.V#",
		"#G.c.c.h.c.c.A#",
		"#c.c.c...c.c.b#",
		"#######.#######",
		"#W.e...E...e.s#",
		"#s.3.........s#",
		"#s............#",
		"###############",
	],
]
const SPECIAL_PROPS := {
	"spc_ecm": {"prop": "Prop_AccessPoint", "size": 1.7, "light": Color(1.0, 0.3, 0.9)},
	"spc_veil": {"prop": "Prop_Light_Wide", "size": 1.8, "light": Color(0.5, 0.4, 1.0)},
	"spc_tractor": {"prop": "Rover_Round", "size": 2.2, "light": Color(0.3, 0.8, 1.0)},
	"spc_nanites": {"prop": "Pickup_Health", "size": 1.3, "light": Color(0.3, 1.0, 0.5)},
}
const CREW_FOLK := ["Casual_Male", "Casual2_Female", "Worker_Male", "Doctor_Female_Young", "Soldier_Female", "Suit_Male", "Worker_Female", "Casual2_Male"]

static func _lvl(modules: Dictionary, slot: String) -> int:
	var id := str(modules.get(slot, ""))
	return clampi(int(id.right(1)), 1, 3) if id != "" else 1

## The player's ship as a level. info: "ship" ("moth" / "runner"), "tier" 1-4, "modules" slot -> id,
## "specials" ids, "fill" 0-1 (how full the hold is), "crew" [{name, race}].
static func ship(info: Dictionary) -> Dictionary:
	var runner := str(info.get("ship", "moth")) != "moth"
	var modules: Dictionary = info.get("modules", {})
	var src: Array = DECKS[clampi(int(info.get("tier", 1)), 1, DECKS.size()) - 1] if runner else MOTH_DECK
	var legend: Dictionary = SHIP.legend.duplicate(true)
	legend["u"] = {"prop": "@bunk", "size": 2.0, "sign": "Sleeping bay"}
	legend["k"] = {"prop": "Ess_Prop_Shelves_WideShort", "size": 2.4, "light": Color(1.0, 0.8, 0.5), "sign": "Galley"}
	# the extras (owner 2026-12-16): Marrow's cat by the bunks. The fish tank is a port thing (port()
	# below); aboard, only the biggest hull has room for one ("a big ship at the end of the game").
	legend["p"] = {"prop": "Cat", "size": 0.75, "use": "cat", "block": false, "turn": 25.0}
	legend["f"] = {"prop": "@tank", "size": 2.0, "use": "tank", "light": Color(0.3, 0.9, 0.8)}
	legend["m"] = {"prop": "Ess_Prop_HealthPack", "size": 1.1, "light": Color(0.3, 1.0, 0.5)}
	legend["t"] = {"prop": "Ess_Prop_Desk_Small", "size": 1.9}
	legend["c"] = [{"prop": "Ess_Prop_Crate", "size": 1.7}, {"prop": "Ess_Prop_Crate_Large", "size": 2.3}, {"prop": "Prop_Crate3", "size": 2.4}][_lvl(modules, "cargo") - 1]
	var eng := _lvl(modules, "engine")
	legend["E"] = [{"prop": "Prop_Vent_Big", "size": 2.2, "light": Color(1.0, 0.6, 0.25)}, {"prop": "Prop_Vent_Big", "size": 2.6, "light": Color(0.3, 0.7, 1.0)},
		{"prop": "Pickup_Sphere", "size": 2.2, "light": Color(0.75, 0.4, 1.0)}][eng - 1]
	legend["E"]["sign"] = "Engine room"
	if eng >= 2:
		legend["e"] = {"prop": "Prop_Fan_Small", "size": 1.6}
	legend["V"] = [{"prop": "Prop_ItemHolder", "size": 1.5, "light": Color(0.3, 0.8, 1.0)}, {"prop": "Pickup_Thunder", "size": 1.7, "light": Color(0.3, 0.8, 1.0)},
		{"prop": "Pickup_Thunder", "size": 2.3, "light": Color(0.5, 1.0, 1.0)}][_lvl(modules, "shields") - 1]
	legend["W"] = [{"prop": "Ess_Prop_Ammo", "size": 1.4}, {"prop": "Prop_Crate4", "size": 2.0, "light": Color(1.0, 0.35, 0.25)},
		{"prop": "Prop_Chest", "size": 2.0, "light": Color(1.0, 0.5, 0.9)}][_lvl(modules, "weapons") - 1]
	var scn := _lvl(modules, "scanner")
	if scn >= 2:
		legend["X"] = {"prop": "Ess_Prop_SatelliteDish", "size": 1.7}
		if scn == 3:
			legend["X"]["light"] = Color(0.4, 1.0, 0.6)
	var hid := _lvl(modules, "hidden")
	if hid == 2:
		legend["h"] = {"prop": "Ess_Prop_Chest", "size": 1.5, "light": Color(0.6, 0.4, 1.0)}
	elif hid == 3:
		legend["h"] = {"prop": "Ess_Prop_Locker", "size": 2.2, "tall": true, "light": Color(0.7, 0.4, 1.0)}
	if str(info.get("hold_label", "")) != "":
		legend["G"]["label"] = str(info.hold_label)
	var crew: Array = info.get("crew", [])
	for i in mini(crew.size(), 4):
		var race := str(crew[i].get("race", "terran"))
		var model: String = CREW_FOLK[absi(hash(str(crew[i].get("name", i)))) % CREW_FOLK.size()]
		# use "talk1".."talk4": the captain talks to them (runner2_game.gd _talk)
		legend[str(i + 1)] = {"npc": model, "race": race, "use": "talk%d" % (i + 1), "label": str(crew[i].get("name", "")), "block": false}
	# crates by how full the hold is; special parts onto their stations in order
	var total := 0
	for row in src:
		total += str(row).count("c")
	var show := int(ceil(clampf(float(info.get("fill", 0.0)), 0.0, 1.0) * total))
	var specials: Array = info.get("specials", [])
	var map: Array = []
	var seen_c := 0
	var seen_s := 0
	for row in src:
		var out := ""
		for ch in str(row):
			if ch == "c":
				out += "c" if seen_c < show else "."
				seen_c += 1
			elif ch == "s":
				var key: String = "." if seen_s >= specials.size() or not SPECIAL_PROPS.has(str(specials[seen_s])) else ["5", "6", "7", "8"][mini(seen_s, 3)]
				if key != ".":
					legend[key] = SPECIAL_PROPS[str(specials[seen_s])]
				out += key
				seen_s += 1
			else:
				out += ch
		map.append(out)
	return {"map": map, "legend": legend, "floor": "Platform_3Plates" if runner else SHIP.floor,
		"walls": ["WallAstra_Straight", "WallAstra_Straight_Window", "WallAstra_Straight_Flat"] if runner else SHIP.walls,
		"glow": Color(0.45, 0.75, 1.0) if runner else Color(1.0, 0.8, 0.6)}

## ---------------------------------------------------------------- ports, one per world
## A port = a floor plan (PORT_PLANS) + a look (LOOKS, mostly one per faction) + the world's own planet
## in the sky. All plans use PORT's legend letters; a service the world lacks is plain floor, and the
## counters turn to face the room by themselves (port() below). WORLD_PORT: world id -> [plan, look].
const PORT_PLANS := {
	"hall": [
		"#################",
		"#M...J...F...O.g#",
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
		"#M.g..J.....F....O#",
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
		"#M..J..F..O..t..Y.g..W#",
		"#.....................#",
		"#.c..p....b...p...c...#",
		"#L......@.R...........#",
		"#D.......rSr......b...#",
		"#######################",
	],
	# a yard that grew without a plan
	"yard": [
		"#################",
		"###M...J..g.#####",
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
		"#D.......R....t..g#",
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
		"#........g#",
		"#D..tR....#",
		"#...rSr.b.#",
		"###########",
	],
	# an outpost: one room and a landing pad (no armourer: too small)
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
## "race": who lives there; the walk view marks them (skin, hair, a head feature: runner2_walk.gd
## _race_head). Robot = Synthari and Alien_Helmet = Sskarn, the two races with a kit body of their own.
const LOOKS := {
	"concord": {"floor": "Platform_Metal", "walls": ["WallBand_Straight", "WallAstra_Straight_Window", "WallBand_Straight", "WallAstra_Straight"],
		"glow": Color(1.0, 0.86, 0.66), "sun": Color(1.0, 0.96, 0.9), "c": ["Ess_Prop_Crate_Large", 2.4], "b": ["Prop_Barrel_Large", 1.6], "p": ["Column_Astra", 4.2],
		"crowd": ["Casual_Male", "Casual2_Female", "Worker_Male", "Suit_Female", "Doctor_Male_Young", "BlueSoldier_Male"], "folk": 5},
	"meridian": {"floor": "Platform_DarkPlates", "walls": ["WallAstra_Straight_Flat", "WallWindow_Straight", "WallAstra_Straight_Flat"],
		"glow": Color(1.0, 0.25, 0.75), "sun": Color(0.55, 0.65, 1.0), "dark": true, "lamp": 2.3, "c": ["Prop_Crate4", 2.0], "b": ["Prop_Light_Floor", 1.2], "p": ["Column_Round", 4.2],
		"crowd": ["Suit_Male", "Suit_Female", "OldClassy_Male", "Casual2_Male", "Casual_Female", "Soldier_Male"], "folk": 6},
	"verdant": {"race": "verdanti", "floor": "Platform_Simple", "walls": ["WallWindow_Straight", "WallAstra_Straight_Window", "WallWindow_Straight", "WallBand_Straight"],
		"glow": Color(0.62, 1.0, 0.45), "sun": Color(1.0, 0.93, 0.7), "c": ["Pickup_Jar", 1.5], "b": ["Prop_ItemHolder", 1.6], "p": ["Column_Pipes", 4.2],
		"crowd": ["Doctor_Female_Young", "Doctor_Male_Young", "Casual_Female", "Worker_Female", "Casual2_Male"], "folk": 4},
	"aerie": {"race": "kestrai", "floor": "Platform_3Plates", "walls": ["WallWindow_Straight", "WallAstra_Straight_Window"],
		"glow": Color(0.6, 0.85, 1.0), "sun": Color(0.92, 0.97, 1.0), "lamp": 1.9, "c": ["Rover_Round", 2.6], "b": ["Ess_Prop_SatelliteDish", 2.0], "p": ["Column_Simple", 4.2],
		"crowd": ["BlueSoldier_Female", "BlueSoldier_Male", "Casual_Male", "Worker_Female"], "folk": 4},
	"deepcourt": {"race": "thalassi", "floor": "Platform_CenterPlate", "walls": ["WallWindow_Straight", "WallAstra_Straight_Flat", "WallWindow_Straight"],
		"glow": Color(0.2, 0.75, 0.95), "sun": Color(0.45, 0.7, 1.0), "dark": true, "lamp": 2.1, "c": ["Pickup_Sphere", 1.4], "b": ["Prop_Light_Floor", 1.2], "p": ["Column_Round", 4.2],
		"crowd": ["Doctor_Female_Young", "Suit_Female", "Casual2_Female", "BlueSoldier_Male"], "folk": 4},
	"synthesis": {"floor": "Platform_CenterPlate", "walls": ["WallAstra_Straight_Flat", "WallAstra_Straight"],
		"glow": Color(0.7, 0.95, 1.0), "sun": Color(0.95, 0.98, 1.0), "lamp": 2.0, "c": ["Prop_Computer", 2.0], "b": ["Prop_AccessPoint", 1.6], "p": ["Column_Simple", 4.2],
		"crowd": ["Robot", "Robot", "Doctor_Male_Young", "Robot", "Suit_Female"], "folk": 5},
	"sunscale": {"race": "ssaryn", "floor": "Platform_X", "walls": ["WallBand_Straight", "WallAstra_Straight_Flat", "WallBand_Straight"],
		"glow": Color(1.0, 0.68, 0.22), "sun": Color(1.0, 0.82, 0.55), "lamp": 2.0, "c": ["Prop_Chest", 1.8], "b": ["Prop_Light_Floor", 1.2], "p": ["Column_Astra", 4.2],
		"crowd": ["Soldier_Male", "Soldier_Female", "BlueSoldier_Male", "Worker_Male"], "folk": 4},
	"veilbound": {"race": "noctari", "floor": "Platform_DarkPlates", "walls": ["WallAstra_Straight", "WallBand_Straight", "WallAstra_Straight_Flat"],
		"glow": Color(0.66, 0.38, 1.0), "sun": Color(0.6, 0.55, 0.9), "dark": true, "lamp": 2.2, "c": ["Ess_Prop_Crate_Tarp", 2.6], "b": ["Ess_Prop_Chest", 1.5], "p": ["Column_Pipes", 4.2],
		"crowd": ["Casual2_Male", "Casual2_Female", "OldClassy_Male", "Suit_Male", "Casual_Male", "Worker_Female"], "folk": 6},
	"bloom": {"race": "mycelari", "floor": "Platform_Squares", "walls": ["WallAstra_Straight", "WallWindow_Straight"],
		"glow": Color(0.75, 1.0, 0.35), "sun": Color(0.85, 0.7, 0.9), "dark": true, "lamp": 2.0, "c": ["Pickup_Jar", 1.8], "b": ["Prop_Vent_Big", 1.8], "p": ["Column_Pipes", 4.2],
		"crowd": ["Worker_Male", "Worker_Female", "Casual_Female"], "folk": 3},
	"hunt": {"floor": "Platform_3Plates", "walls": ["WallBand_Straight", "WallAstra_Straight"],
		"glow": Color(1.0, 0.32, 0.2), "sun": Color(1.0, 0.7, 0.55), "dark": true, "lamp": 2.1, "c": ["Ess_Prop_Ammo", 1.4], "b": ["Ess_Prop_Barrel1", 1.5], "p": ["Column_Round", 4.2],
		"crowd": ["Alien_Helmet", "Soldier_Male", "Alien_Helmet", "Soldier_Female", "Worker_Male"], "folk": 5},
	"ashscale": {"race": "ssaryn_ash", "floor": "Platform_X", "walls": ["WallAstra_Straight_Flat", "WallBand_Straight"],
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
	"sunken_orbital": ["yard", "deepcourt"], "halcyon_core": ["citadel", "synthesis"], "sunspire_citadel": ["citadel", "sunscale"],
	"drift_market": ["street", "veilbound"], "bloomfall": ["yard", "bloom"], "wreck_of_the_starlight": ["camp", "scrap"],
	"meridian_station": ["ring", "meridian"], "the_gilded_rock": ["hall", "veilbound"], "null_point": ["camp", "pirate"],
	"brimstone_reach": ["hall", "hunt"], "the_cinder_fort": ["citadel", "ashscale"],
	"hollow_gate_alpha": ["yard", "hollow"], "architect_ruins": ["camp", "hollow"], "the_ledger_core": ["spire", "hollow"],
}

## Ports with a fish tank against the far wall (owner 2026-12-16: "i meant in the port"): the Thalassi
## water worlds, the first port and a few rich ones. The alien fish is the same three-eyed kind.
const TANK_WORLDS := ["cradle_station", "abyssal_reef", "sunken_orbital", "meridian_station", "brass_garden", "drift_market", "halcyon_core", "aerie_spire"]

## The port of a world as a level for the walk view. `view` = the world's planet picture key (it hangs in
## the sky beyond the far wall).
## `story`: a label for a story spot (a red key card two steps from where the captain stands, use id
## "story"); "" = none.
## Your quarters at your home port (plan step 7; runner2_estate.gd). One room: the door back to the
## port (R), the house terminal (T: berth, warehouse, furniture) and a place for each piece of
## furniture, empty floor until you buy it:
##   u bed   s trophy shelves   f fish tank   k gun locker   d chart desk   l lamp   a strongbox   v rover
const HOME_MAP := [
	"###########",
	"#u.s.T.f.k#",
	"#.........#",
	"#d.......l#",
	"#....@....#",
	"#a...R...v#",
	"###########",
]
const HOME_LEGEND := {
	"R": {"prop": "Door_Frame_Square", "size": 3.8, "use": "home_out", "block": false, "light": Color(0.3, 1.0, 0.5)},
	"T": {"prop": "Prop_Computer", "size": 2.0, "use": "furnish", "light": Color(0.4, 0.9, 1.0)},
	"u": {"prop": "@bunk", "size": 2.0, "use": "bed", "light": Color(1.0, 0.8, 0.5)},
	"s": {"prop": "Ess_Prop_Shelves_WideTall", "size": 2.8, "use": "trophy", "light": Color(1.0, 0.85, 0.3)},
	"f": {"prop": "@tank", "size": 2.0, "use": "tank", "light": Color(0.3, 0.9, 0.8)},
	"k": {"prop": "Ess_Prop_Locker", "size": 2.2, "tall": true, "use": "locker", "light": Color(1.0, 0.4, 0.3)},
	"d": {"prop": "Ess_Prop_Desk_L", "size": 2.6, "use": "chart", "turn": 90.0, "light": Color(0.5, 0.7, 1.0)},
	"l": {"prop": "Prop_Light_Floor", "size": 1.6, "light": Color(1.0, 0.75, 0.4)},
	"a": {"prop": "Ess_Prop_Chest", "size": 1.6, "use": "store", "turn": 90.0, "light": Color(1.0, 0.85, 0.3)},
	"v": {"prop": "Rover_Round", "size": 1.6, "use": "rover", "light": Color(0.3, 0.8, 1.0)},
}

## `letters`: the plan letters of the furniture owned (Estate.FURNITURE[id].letter).
static func home(letters: Array) -> Dictionary:
	var map := []
	for row in HOME_MAP:
		var r := ""
		for ch in String(row):
			r += "." if "usfkdlav".contains(ch) and not letters.has(ch) else ch
		map.append(r)
	return {"map": map, "legend": HOME_LEGEND.duplicate(true), "floor": "Platform_Squares",
		"walls": ["WallAstra_Straight_Flat", "WallAstra_Straight_Window", "WallAstra_Straight_Flat"],
		"glow": Color(1.0, 0.8, 0.55), "lamp": 1.9 if letters.has("l") else 1.2}

## `home`: the sign's words when this port is your home ("" = it is not): a door to your quarters.
static func port(world: String, view: String = "", story: String = "", shard: bool = false, home: String = "") -> Dictionary:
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
	if story != "":
		map = map.duplicate()
		for y in map.size():
			var at := str(map[y]).find("@")
			if at < 0:
				continue
			for dx in [2, -2, 1, -1]:
				var row := str(map[y])
				if at + dx > 0 and at + dx < row.length() and row[at + dx] == ".":
					map[y] = row.substr(0, at + dx) + "Q" + row.substr(at + dx + 1)
					legend["Q"] = {"prop": "Pickup_KeyCard", "size": 1.2, "use": "story", "label": story, "block": false, "light": Color(1.0, 0.3, 0.25)}
					break
			break
	if world in TANK_WORLDS:
		map = map.duplicate()
		# against the far wall, floor on both sides and in front, the same spot every visit
		var spots := []
		for y in range(1, map.size() - 1):
			var row := String(map[y])
			for x in range(1, row.length() - 1):
				if row[x] == "." and String(map[y - 1])[x] == "#" and row[x - 1] == "." and row[x + 1] == "." and String(map[y + 1])[x] == ".":
					spots.append(Vector2i(x, y))
		if not spots.is_empty():
			var t: Vector2i = spots[absi(hash(world + "tank")) % spots.size()]
			var trow: String = map[t.y]
			map[t.y] = trow.substr(0, t.x) + "f" + trow.substr(t.x + 1)
			legend["f"] = {"prop": "@tank", "size": 2.0, "use": "tank", "light": Color(0.3, 0.9, 0.8)}
	if home != "":
		map = map.duplicate()
		# your quarters' door: against the far wall like the tank, a spot of its own
		var doors := []
		for y in range(1, map.size() - 1):
			var row := String(map[y])
			for x in range(1, row.length() - 1):
				if row[x] == "." and String(map[y - 1])[x] == "#" and row[x - 1] == "." and row[x + 1] == "." and String(map[y + 1])[x] == ".":
					doors.append(Vector2i(x, y))
		if not doors.is_empty():
			var hd: Vector2i = doors[absi(hash(world + "home")) % doors.size()]
			var hrow: String = map[hd.y]
			map[hd.y] = hrow.substr(0, hd.x) + "H" + hrow.substr(hd.x + 1)
			legend["H"] = {"prop": "Door_Simple", "size": 3.4, "use": "home", "label": home, "light": Color(1.0, 0.8, 0.5)}
	if shard:
		map = map.duplicate()   # the plans are constants
		# this world's Ledger shard (the collectible): one open cell well away from the berth, the same
		# one every visit
		var at_y := -1
		var at_x := -1
		for y in map.size():
			if String(map[y]).find("@") >= 0:
				at_y = y
				at_x = String(map[y]).find("@")
		var cells := []
		for y in map.size():
			for x in String(map[y]).length():
				if String(map[y])[x] != "." or absi(x - at_x) + absi(y - at_y) < 4:
					continue
				# open floor all round: never under a counter's keeper or against a wall
				var clear := true
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var ny: int = y + o.y
					var nx: int = x + o.x
					if ny < 0 or ny >= map.size() or nx < 0 or nx >= String(map[ny]).length() or String(map[ny])[nx] != ".":
						clear = false
				if clear:
					cells.append(Vector2i(x, y))
		if not cells.is_empty():
			var c: Vector2i = cells[absi(hash(world + "shard")) % cells.size()]
			var row: String = map[c.y]
			map[c.y] = row.substr(0, c.x) + "q" + row.substr(c.x + 1)
			legend["q"] = {"prop": "Pickup_Sphere", "size": 0.9, "use": "shard", "block": false, "light": Color(0.75, 0.45, 1.0)}
	return {"port": true, "plan": pick[0], "look": pick[1], "map": map, "legend": legend, "floor": look.floor, "walls": look.walls,
		"glow": look.glow, "sun": look.sun, "dark": look.get("dark", false), "lamp": look.get("lamp", 1.6),
		"crowd": look.crowd, "folk": look.folk, "race": look.get("race", "terran"), "view": view, "seed": float(hash(world) % 1000) / 37.0}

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

## Every story level has one boss, letter B (plan step 4; the kinds are in runner2_walk.gd ENEMIES):
## "warden" at Gamma 7, "engine" in office nine, "chief" in the brig, "prime" at the Ledger Core.
## Act I set piece (quest N03): berth Gamma 7 in the wreck ring, Marrow's real ship dark at the far end,
## scavenger machines all over the dock.
## Act IV set piece: the Ledger Core, the long fight. Two halls and the Keeper's room; Marrow sits at
## the north wall. More machines than any other level and four health packs.
const CORE := {
	"floor": "Platform_CenterPlate", "walls": ["WallAstra_Straight_Flat", "WallWindow_Straight", "WallAstra_Straight_Flat"],
	"glow": Color(0.7, 0.4, 1.0), "dark": true, "view": "hazard_blackholes", "seed": 12.0,
	"map": [
		"###############",
		"#..S...K...S..#",
		"#.e..x.P.x..e.#",
		"#....B.h......#",
		"#####.....#####",
		"#d.....e.....d#",
		"#..c.......c..#",
		"#x..h.....h..x#",
		"#####.....#####",
		"#e.....d.....e#",
		"#..c...h...c..#",
		"#d.....b.....d#",
		"#......@......#",
		"###############",
	],
	"legend": {
		"K": {"npc": "OldClassy_Male", "still": true, "light": Color(0.75, 0.5, 1.0), "sign": "Keeper"},
		"B": {"enemy": "prime"},
		"P": {"prop": "Prop_Computer", "size": 1.6},
		"S": {"prop": "Ess_Prop_Shelves_WideTall", "size": 3.0},
		"e": {"enemy": "robot"},
		"d": {"enemy": "drone"},
		"x": {"enemy": "alien"},
		"c": {"prop": "Ess_Prop_Crate_Large", "size": 2.4},
		"b": {"prop": "Prop_Barrel_Large", "size": 1.6},
		"h": {"prop": "Ess_Prop_HealthPack", "size": 0.8, "pickup": "health", "block": false, "light": Color(0.3, 1.0, 0.4)},
	},
}

## Act III set piece: the brig of an Ashscale raider docked at the Cinder Fort. The prisoner waits
## behind the north wall; "raider" = an Ashscale Ssaryn with a gun (runner2_walk.gd ENEMIES).
const BRIG := {
	"floor": "Platform_Metal", "walls": ["WallBand_Straight", "WallAstra_Straight"],
	"glow": Color(1.0, 0.4, 0.2), "dark": true, "view": "world_fire", "seed": 3.0,
	"map": [
		"###############",
		"#..c...J...c..#",
		"#.r....B....r.#",
		"######...######",
		"#r.....d.....r#",
		"#..c...h...c..#",
		"#d.....r.....d#",
		"#......b......#",
		"#..h...@......#",
		"###############",
	],
	"legend": {
		"J": {"npc": "Worker_Male", "still": true, "light": Color(0.4, 0.8, 1.0), "sign": "Brig"},
		"B": {"enemy": "chief"},
		"r": {"enemy": "raider"},
		"d": {"enemy": "drone"},
		"c": {"prop": "Ess_Prop_Crate_Large", "size": 2.4},
		"b": {"prop": "Prop_Barrel_Large", "size": 1.6},
		"h": {"prop": "Ess_Prop_HealthPack", "size": 0.8, "pickup": "health", "block": false, "light": Color(0.3, 1.0, 0.4)},
	},
}

## Act II set piece: office nine on Sunken Orbital, a Thalassi station half under water ("flood" = the
## water's height in metres over the floor). Marrow's desk is behind the north wall; the Ledger's audit
## machines still hold the hall.
const OFFICE := {
	"floor": "Platform_CenterPlate", "walls": ["WallWindow_Straight", "WallAstra_Straight_Flat", "WallWindow_Straight"],
	"glow": Color(0.25, 0.8, 0.9), "dark": true, "view": "water", "seed": 9.0, "flood": 0.22,
	"map": [
		"###############",
		"#..S..KP..S..L#",
		"#.e....C....e.#",
		"######...######",
		"#d.....B.....d#",
		"#..c...h...c..#",
		"#e...........d#",
		"#......b......#",
		"#..h...@......#",
		"###############",
	],
	"legend": {
		"K": {"prop": "Ess_Prop_Desk_L", "size": 3.0, "light": Color(0.3, 0.9, 1.0), "sign": "M. Marrow"},
		"P": {"prop": "Prop_Computer", "size": 1.6},
		"C": {"prop": "Ess_Prop_Chair", "size": 1.2},
		"S": {"prop": "Ess_Prop_Shelves_WideTall", "size": 3.0},
		"L": {"prop": "Ess_Prop_Locker", "size": 2.2},
		"B": {"enemy": "engine"},
		"e": {"enemy": "robot"},
		"d": {"enemy": "drone"},
		"c": {"prop": "Ess_Prop_Crate_Large", "size": 2.4},
		"b": {"prop": "Prop_Barrel_Large", "size": 1.6},
		"h": {"prop": "Ess_Prop_HealthPack", "size": 0.8, "pickup": "health", "block": false, "light": Color(0.3, 1.0, 0.4)},
	},
}

const GAMMA := {
	"floor": "Platform_Squares", "walls": ["WallAstra_Straight", "WallBand_Straight", "WallAstra_Straight_Window"],
	"glow": Color(1.0, 0.62, 0.3), "dark": true, "view": "earth", "seed": 7.0,
	"map": [
		"###############",
		"#......Z......#",
		"#.e....r....e.#",
		"#..c...B...c..#",
		"####..d.d..####",
		"#.............#",
		"#x..c..h..c..x#",
		"#......b......#",
		"#..h...@......#",
		"###############",
	],
	"legend": {
		"Z": {"prop": "Ship_Striker", "size": 10.0, "light": Color(0.4, 0.7, 1.0)},
		"B": {"enemy": "warden"},
		"r": {"prop": "Prop_Rail_4", "size": 3.0},
		"e": {"enemy": "robot"},
		"d": {"enemy": "drone"},
		"x": {"enemy": "alien"},
		"c": {"prop": "Prop_Crate3", "size": 2.2},
		"b": {"prop": "Rover_2", "size": 2.8},
		"h": {"prop": "Ess_Prop_HealthPack", "size": 0.8, "pickup": "health", "block": false, "light": Color(0.3, 1.0, 0.4)},
	},
}

## What stands at a usable spot: [icon, English name] (the game translates the name).
const USES := {
	"helm": ["🚀", "Helm"], "computer": ["☰", "Ship computer"], "crew": ["🧑‍🚀", "Crew"], "captain": ["⭐", "Captain's desk"],
	"hold": ["📦", "Cargo hold"], "airlock": ["🚪", "Airlock"], "market": ["🛒", "Market"], "jobs": ["❗", "Job board"],
	"fixer": ["🤝", "Fixer"], "office": ["🏛", "Faction office"], "shipyard": ["🔧", "Shipyard"], "laundry": ["🧺", "The laundry"],
	"kessel": ["💰", "Kessel's collector"], "desk": ["⚓", "Port desk"], "crew_hire": ["🧑‍🚀", "Crew for hire"], "ship": ["🚀", "Your ship"],
	"story": ["❗", "Story"],
	"cat": ["🐈", "Debt, the cat"], "tank": ["🐟", "Fish tank"], "shard": ["💠", "Ledger shard"],
	"arms": ["🔫", "Armourer"],
	"home": ["🏠", "Your quarters"], "home_out": ["🚪", "Back to the port"], "furnish": ["🏠", "House terminal"],
	"bed": ["🛏", "Bed"], "trophy": ["🏆", "Trophy shelves"], "locker": ["🔫", "Gun locker"], "chart": ["🗺", "Chart desk"],
	"store": ["🧰", "Strongbox"], "rover": ["🤖", "The rover"],
	"talk1": ["💬", "Talk"], "talk2": ["💬", "Talk"], "talk3": ["💬", "Talk"], "talk4": ["💬", "Talk"],
}

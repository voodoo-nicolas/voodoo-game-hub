extends RefCounted

## Sniper Shot: everything that is a list. The women, the rifles, the gear, the outfits, the four places, the rivals
## of the Ladder. Numbers only; sniper_shot_engine.gd uses them, sniper_shot_carousel.gd sells them.
## Coins are play money: won by playing, never sold.

## hair: long / parted / tail / short. wear: things on her head (sniper_shot_woman.gd _wear()).
const WOMEN := [
	{"id": "vega", "name": "Vega", "line": "Calm hands, quick feet.", "hair": "long", "hair_col": "2a1b14", "wear": ["shades_up"], "price": 0},
	{"id": "rio", "name": "Rio", "line": "Grew up on the docks. Never missed a gull.", "hair": "tail", "hair_col": "3a2216", "wear": ["bandana"], "price": 400},
	{"id": "blaze", "name": "Blaze", "line": "Loud suit. Louder rifle.", "hair": "tail", "hair_col": "b8401c", "wear": ["shades"], "price": 700},
	{"id": "marshal", "name": "Marshal", "line": "The law, from very far away.", "hair": "long", "hair_col": "7a3a1c", "wear": ["cowboy"], "price": 1000},
	{"id": "viper", "name": "Viper", "line": "You walked past her twice.", "hair": "tail", "hair_col": "15110e", "wear": ["cap"], "price": 1400},
	{"id": "frost", "name": "Frost", "line": "Her pulse is forty. On a bad day.", "hair": "long", "hair_col": "ece3cf", "wear": ["beret"], "price": 1900},
	{"id": "duchess", "name": "Duchess", "line": "Dressed for the party after.", "hair": "long", "hair_col": "e2b95e", "wear": ["shades", "earrings"], "price": 2500},
	{"id": "nyx", "name": "Nyx", "line": "Works nights.", "hair": "short", "hair_col": "c9c4dc", "wear": ["visor"], "price": 3200},
]

## dmg: a body hit. sway: how much the scope drifts. zoom: how close it looks. blast: how much wall a
## shot takes out (metres). No rifle is best at everything.
const RIFLES := [
	{"id": "driftwood", "name": "Driftwood", "line": "Old, honest, straight.", "dmg": 25, "sway": 1.0, "zoom": 5.0, "blast": 0.60, "price": 0, "stock": "7a4a28", "metal": "2a2c32", "glow": "", "kind": 0},
	{"id": "heron", "name": "Heron", "line": "Light. Hardly sways.", "dmg": 24, "sway": 0.55, "zoom": 6.0, "blast": 0.56, "price": 500, "stock": "e9e4d6", "metal": "4a5a68", "glow": "", "kind": 1},
	{"id": "mason", "name": "Mason", "line": "Hates walls.", "dmg": 23, "sway": 1.05, "zoom": 5.0, "blast": 0.95, "price": 900, "stock": "4a4f3a", "metal": "20221c", "glow": "", "kind": 2},
	{"id": "longview", "name": "Longview", "line": "Counts your eyelashes.", "dmg": 28, "sway": 0.85, "zoom": 8.5, "blast": 0.58, "price": 1500, "stock": "8a1c22", "metal": "26262c", "glow": "", "kind": 1},
	{"id": "thunder", "name": "Thunderhead", "line": "Heavy hit, heavy kick.", "dmg": 34, "sway": 1.35, "zoom": 6.0, "blast": 0.70, "price": 2400, "stock": "2a2a30", "metal": "c9a24a", "glow": "", "kind": 2},
	{"id": "aurora", "name": "Aurora", "line": "Not from around here.", "dmg": 30, "sway": 0.75, "zoom": 7.0, "blast": 0.68, "price": 3600, "stock": "1c1830", "metal": "3a3560", "glow": "7af0ff", "kind": 3},
]

## Gear: levels 0..5, in coins. Off in online duels: there everybody is even.
## Ids never change (they are in the saves); the owner renamed vest and boots to what they give (2026-12-25).
const GEAR := [
	{"id": "vest", "name": "Max HP", "line": "+6 max HP per level", "add": 6.0, "prices": [150, 300, 550, 900, 1400]},
	{"id": "barrel", "name": "Barrel", "line": "+1 damage per level", "add": 1.0, "prices": [200, 400, 700, 1100, 1700]},
	{"id": "bipod", "name": "Bipod", "line": "8% steadier per level", "add": 0.08, "prices": [120, 250, 450, 750, 1200]},
	{"id": "boots", "name": "Movement Speed", "line": "+5% speed per level", "add": 0.05, "prices": [120, 250, 450, 750, 1200]},
	{"id": "scope", "name": "Scope", "line": "+8% zoom per level", "add": 0.08, "prices": [150, 300, 550, 900, 1400]},
	{"id": "grips", "name": "Grips", "line": "12% less recoil per level", "add": 0.12, "prices": [120, 250, 450, 750, 1200]},
]

## Vanity clothing: looks only, on any woman. Bought with coins, won in the free crate, free for hub
## subscribers. Painted by tools/sniper_shot_art.py (tex/o_<id>.webp over her bare skin); wear = things
## built in code (sniper_shot_woman.gd), skirt = [hem height, colour, flare] or [] for none.
const OUTFITS := [
	{"id": "nurse", "name": "Night Nurse", "line": "This will only hurt a lot.", "price": 1200, "wear": ["nurse_cap"], "skirt": [0.80, "f4f1ec", 1.0]},
	{"id": "secretary", "name": "Secretary", "line": "Your three o'clock is cancelled.", "price": 1200, "wear": ["specs", "bun"], "skirt": [0.66, "2c2a33", 0.25]},
	{"id": "maid", "name": "Maid", "line": "She cleans up afterwards.", "price": 1500, "wear": ["maid_band"], "skirt": [0.80, "17161c", 1.15]},
	{"id": "officer", "name": "Officer", "line": "You have the right to stay down.", "price": 1500, "wear": ["officer_cap", "shades"], "skirt": [0.78, "1d2b4a", 0.6]},
	{"id": "angel", "name": "Angel", "line": "Heaven sent. Special delivery.", "price": 1800, "wear": ["halo", "wings"], "skirt": [0.78, "fbf7ea", 1.1]},
	{"id": "devil", "name": "Devil", "line": "Bad to the last round.", "price": 1800, "wear": ["horns", "tail"], "skirt": []},
]

## The free daily crate (owner 2026-12-25): what is inside is drawn at random. w = chances in a hundred.
## An outfit she does not have yet; when she has them all, CRATE_SPARE coins instead.
const CRATE := [
	{"coins": 75, "w": 50},
	{"coins": 200, "w": 30},
	{"coins": 500, "w": 5},
	{"coins": 1000, "w": 1},
	{"outfit": true, "w": 14},
]
const CRATE_SPARE := 500

## The four places. props for one island; both islands of a duel get the same set, mirrored.
## walls: [centre x, width, height] metres; crates: [x, how many high]; barrels: x.
const ARENAS := [
	{"id": "cove", "name": "Sunset Cove", "walls": [[-3.4, 3.6, 2.2], [2.9, 3.0, 2.2]], "crates": [[0.1, 2], [5.6, 1]], "barrels": [-6.0, 0.95]},
	{"id": "canyon", "name": "Red Canyon", "walls": [[0.0, 3.8, 2.4], [5.2, 2.2, 1.8]], "crates": [[-3.3, 2], [-4.2, 1]], "barrels": [-2.45, 3.1]},
	{"id": "glacier", "name": "Glacier Bay", "walls": [[-4.6, 2.8, 2.0], [-0.4, 2.2, 2.4], [3.9, 2.8, 2.0]], "crates": [[1.7, 1]], "barrels": [-2.3, 6.0]},
	{"id": "rooftop", "name": "Neon Rooftops", "walls": [[-2.2, 4.2, 2.0], [4.4, 3.4, 2.4]], "crates": [[1.2, 2]], "barrels": [-5.2, 2.0]},
]

## The Ladder, bottom to top. skill 0..1 drives her aim, her nerves and how well she hides.
const RIVALS := [
	{"who": "rio", "name": "Coral", "arena": 0, "skill": 0.10, "hp": 80, "rifle": "driftwood", "prize": 80},
	{"who": "marshal", "name": "Dusty", "arena": 1, "skill": 0.18, "hp": 90, "rifle": "driftwood", "prize": 100},
	{"who": "frost", "name": "Sleet", "arena": 2, "skill": 0.26, "hp": 100, "rifle": "heron", "prize": 120},
	{"who": "nyx", "name": "Static", "arena": 3, "skill": 0.34, "hp": 100, "rifle": "heron", "prize": 140},
	{"who": "viper", "name": "Mangrove", "arena": 0, "skill": 0.42, "hp": 105, "rifle": "mason", "prize": 160},
	{"who": "blaze", "name": "Ember", "arena": 1, "skill": 0.50, "hp": 110, "rifle": "mason", "prize": 180},
	{"who": "duchess", "name": "Lady Hale", "arena": 2, "skill": 0.58, "hp": 115, "rifle": "longview", "prize": 210},
	{"who": "vega", "name": "Echo", "arena": 3, "skill": 0.66, "hp": 120, "rifle": "longview", "prize": 240},
	{"who": "marshal", "name": "Judge", "arena": 1, "skill": 0.74, "hp": 125, "rifle": "thunder", "prize": 270},
	{"who": "frost", "name": "Whiteout", "arena": 2, "skill": 0.82, "hp": 130, "rifle": "longview", "prize": 300},
	{"who": "blaze", "name": "Wildfire", "arena": 0, "skill": 0.90, "hp": 135, "rifle": "thunder", "prize": 350},
	{"who": "nyx", "name": "Midnight", "arena": 3, "skill": 1.00, "hp": 145, "rifle": "aurora", "prize": 500},
]
const QUICK_NAMES := ["Sable", "Juno", "Indigo", "Wren", "Tempest", "Onyx", "Clover", "Raven"]
const QUICK_SKILL := [0.15, 0.45, 0.85]     # Easy, Normal, Hard
const QUICK_PRIZE := [40, 70, 110]

static func find(list: Array, id: String) -> Dictionary:
	for d in list:
		if str(d.id) == id:
			return d
	return list[0]

static func index_of(list: Array, id: String) -> int:
	for i in list.size():
		if str(list[i].id) == id:
			return i
	return 0

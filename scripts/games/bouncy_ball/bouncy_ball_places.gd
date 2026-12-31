extends RefCounted

## Ball Climb: the 20 places you climb, 5 levels each (2026-12-29, owner: "expand this game. It can be rotating
## towers that you climb, as well as non rotating buildings, walls, etc. add in more textures, scenery").
## Only data. The rules read shape / spin / favor / mix / drop / wind (bouncy_ball_climb.gd), the picture reads
## the rest (bouncy_ball_world.gd, bouncy_ball_decor.gd, bouncy_ball_scenery.gd).
##   shape   the line of the wall (bouncy_ball_path.gd SHAPES); spin = its floors turn by themselves
##   favor   the trap that turns up most: 1 spikes, 2 crumble, 3 sliding, 4 slime, 6 ice, 7 cloud, 8 lift, 9 belt
##           (the Climb kinds; never 5, the flag), -1 none, -2 saw blades
##   mix     chance per ledge of the machines and ledges that belong here
##   drop    what falls from above; wind = gusts that push the ball
##   wall / ledge / ground   pictures in tex/places.pak, with their tint
##   style   how a ledge is built: th thickness, lip, foot (corbel, strut, none), trim (snow, drip, moss, rail)
##   decor   things on the wall; skyline and tall things round it; "far" = the drawn horizon
##   sky     top, horizon, haze; sun = colour, strength; night = the same place at night on the next round
##   tip     one line shown on the first level of the place

const LEVELS := 5                    # levels per place

const LIST := [
	{"name": "Twilight Keep", "shape": "round", "favor": -1, "mix": {},
		"wall": "castle", "wall_tint": "d8d8e8", "ledge": "tile", "ledge_tint": "b4c0ff", "band": "4a4a92", "edge": "9fb8ff", "win": "38e0ff",
		"style": {"th": 0.55, "lip": 0.07, "foot": "corbel"}, "decor": ["slit", "slit", "banner", "torch", "shield"],
		"sky": ["1a1048", "8a5ad0"], "sun": ["d8c8ff", 1.15], "ambient": "a898f0", "stars": 1.0, "ground": "grass", "ground_tint": "5a5aa8", "far": "hills", "far_col": "3a2a78",
		"tall": ["keep", "pine", "rockspire"], "air": ""},
	{"name": "Red Brick Row", "shape": "block", "favor": 8, "mix": {"lift": 0.16},
		"wall": "town", "wall_tint": "ffffff", "ledge": "tile", "ledge_tint": "e8dcc8", "band": "e0cdb0", "edge": "fff4dc", "win": "ffd070",
		"style": {"th": 0.42, "lip": 0.05, "foot": "strut", "trim": "rail"}, "decor": ["townwindow", "townwindow", "townwindow", "awning", "drainpipe", "aircon"],
		"sky": ["3a6ac8", "ffc08a"], "sun": ["ffe0b0", 1.35], "ambient": "c8c0e0", "stars": 0.0, "ground": "street", "ground_tint": "ffffff", "far": "city", "far_col": "a87a90",
		"tall": ["house", "house", "watertower"], "air": "", "tip": "Red and yellow platforms are lifts: ride them up."},
	{"name": "Emerald Spire", "shape": "round", "favor": 2, "mix": {},
		"wall": "moss", "wall_tint": "ffffff", "ledge": "tile", "ledge_tint": "a8cc9c", "band": "4c6a50", "edge": "d8ffb0", "win": "d0ff6a",
		"style": {"th": 0.55, "lip": 0.05, "foot": "corbel", "trim": "moss"}, "decor": ["vines", "vines", "slit", "fern", "torch"],
		"sky": ["2a8a9a", "c8f0b0"], "sun": ["fff4c8", 1.4], "ambient": "a8d8b8", "stars": 0.0, "ground": "grass", "ground_tint": "a8d890", "far": "forest", "far_col": "3a8a6a",
		"tall": ["jungle", "jungle", "palm", "ruin"], "air": "leaves"},
	{"name": "Red Canyon", "shape": "canyon", "favor": 2, "mix": {}, "drop": ["rock", 0.5],
		"wall": "canyon", "wall_tint": "ffffff", "ledge": "rock", "ledge_tint": "ffe0bc", "band": "b0583a", "edge": "ffe0b0", "win": "ffd080",
		"style": {"th": 0.6, "lip": 0.0, "foot": "corbel"}, "decor": ["boulder", "boulder", "drybush", "ladder", "lantern"],
		"sky": ["2a7ad0", "ffd8a0"], "sun": ["fff0d0", 1.5], "ambient": "e0c0b0", "stars": 0.0, "ground": "sand", "ground_tint": "f0a878", "far": "mesa", "far_col": "c8704a",
		"tall": ["mesa", "mesa", "cactus", "arch"], "air": "dust", "tip": "Watch for falling rocks: they shake before they drop."},
	{"name": "Clockwork Tower", "shape": "round", "spin": true, "favor": 3, "mix": {},
		"wall": "brass", "wall_tint": "ffffff", "ledge": "tread", "ledge_tint": "ffe0a8", "band": "6a4420", "edge": "ffe08a", "win": "ffcc40",
		"style": {"th": 0.34, "lip": 0.06, "foot": "strut"}, "decor": ["gear", "gear", "gear", "clock", "pipe", "gauge"],
		"sky": ["28607c", "ffd0a0"], "sun": ["ffe0a8", 1.35], "ambient": "c8c0b8", "stars": 0.0, "ground": "street", "ground_tint": "a88860", "far": "city", "far_col": "7a5838",
		"tall": ["chimney", "bigear", "house"], "air": "smoke", "tip": "The floors of this tower turn. Ride along, or roll against them."},
	{"name": "Glass Heights", "shape": "block", "favor": 8, "mix": {"lift": 0.14, "belt": 0.06},
		"wall": "glass", "wall_tint": "ffffff", "ledge": "tread", "ledge_tint": "b8c8e0", "band": "3c4c70", "edge": "6af0ff", "win": "ff5ad8",
		"style": {"th": 0.30, "lip": 0.05, "foot": "strut", "trim": "neon"}, "decor": ["neon", "neon", "aircon", "billboard", "dish"],
		"sky": ["060a28", "5a2a8a"], "sun": ["b0b8ff", 0.9], "ambient": "8a90e0", "stars": 0.5, "ground": "street", "ground_tint": "4a4a78", "far": "neoncity", "far_col": "2a1c58",
		"tall": ["skyscraper", "skyscraper", "skyscraper"], "air": ""},
	{"name": "Frost Tower", "shape": "round", "favor": 6, "mix": {"ice": 0.12}, "drop": ["icicle", 0.4],
		"wall": "ice", "wall_tint": "ffffff", "ledge": "tile", "ledge_tint": "d8f0ff", "band": "88b8e0", "edge": "ffffff", "win": "6af0ff",
		"style": {"th": 0.5, "lip": 0.0, "foot": "corbel", "trim": "snow"}, "decor": ["icicles", "icicles", "slit", "banner"],
		"sky": ["2a5ab0", "d8f0ff"], "sun": ["ffffff", 1.25], "ambient": "b8d0f8", "stars": 0.0, "ground": "snow", "ground_tint": "ffffff", "far": "peaks", "far_col": "8ab0dc",
		"tall": ["snowpine", "snowpine", "icespire"], "air": "snow", "tip": "Ice is slippery: brake early."},
	{"name": "Grand Library", "shape": "flat", "favor": 2, "mix": {"lift": 0.08}, "drop": ["book", 0.5],
		"wall": "books", "wall_tint": "ffffff", "ledge": "plank", "ledge_tint": "ffffff", "band": "6a3c20", "edge": "f0d8a0", "win": "ffd080",
		"style": {"th": 0.26, "lip": 0.04, "foot": "strut"}, "decor": ["libladder", "lantern", "painting", "bookpile", "bust"],
		"sky": ["2a1810", "a86a38"], "sun": ["ffe0b0", 1.2], "ambient": "e0b890", "stars": 0.0, "ground": "parquet", "ground_tint": "ffffff", "far": "hall", "far_col": "4a2c1a",
		"tall": ["column", "bookcase", "chandelier"], "air": "dust", "tip": "Loose books fall off the shelves. Wait for them to land."},
	{"name": "Ember Fort", "shape": "bastion", "favor": 1, "mix": {},
		"wall": "basalt", "wall_tint": "ffffff", "ledge": "tile", "ledge_tint": "f0c4ac", "band": "4a3034", "edge": "ffb070", "win": "ff7a20", "glow": "ff7a28",
		"style": {"th": 0.55, "lip": 0.07, "foot": "corbel"}, "decor": ["lavafall", "torch", "chain", "slit", "banner"],
		"sky": ["1c0808", "d8481c"], "sun": ["ffb080", 1.2], "ambient": "c88070", "stars": 0.0, "ground": "lava", "ground_tint": "ffffff", "far": "volcano", "far_col": "4a1818",
		"tall": ["basaltspire", "basaltspire", "keep"], "air": "embers"},
	{"name": "Mossy Well", "shape": "well", "favor": 2, "mix": {"lift": 0.06},
		"wall": "well", "wall_tint": "ffffff", "ledge": "plank", "ledge_tint": "ffecc8", "band": "7a8a86", "edge": "b8ffb0", "win": "9affc0",
		"style": {"th": 0.34, "lip": 0.0, "foot": "strut", "trim": "moss"}, "decor": ["vines", "fern", "fern", "chain", "lantern", "waterspout"],
		"sky": ["bff0ff", "5a9a90"], "sun": ["f4fff0", 1.45], "ambient": "c0e8d8", "stars": 0.0, "ground": "water", "ground_tint": "2a7a78", "far": "none", "far_col": "2a4a48",
		"tall": [], "air": "drips", "tip": "You are inside the shaft now: climb to the light."},
	{"name": "Candy Castle", "shape": "round", "spin": true, "favor": 4, "mix": {},
		"wall": "candy", "wall_tint": "ffffff", "ledge": "snow", "ledge_tint": "ffc8e4", "band": "ff8ac0", "edge": "ffffff", "win": "8af0ff",
		"style": {"th": 0.5, "lip": 0.0, "foot": "none", "trim": "drip"}, "decor": ["lolly", "lolly", "cane", "gumdrop", "gumdrop"],
		"sky": ["7ac8ff", "ffd0ec"], "sun": ["fff4f8", 1.3], "ambient": "f8d0f0", "stars": 0.0, "ground": "snow", "ground_tint": "ffc0e0", "far": "hills", "far_col": "ff9ad0",
		"tall": ["biglolly", "biglolly", "bigcane", "cupcake"], "air": ""},
	{"name": "Desert Temple", "shape": "hex", "favor": 1, "mix": {"lift": 0.06},
		"wall": "temple", "wall_tint": "ffffff", "ledge": "tile", "ledge_tint": "ffdc9c", "band": "b8803c", "edge": "fff0c0", "win": "ff9a30",
		"style": {"th": 0.5, "lip": 0.06, "foot": "corbel"}, "decor": ["halfcolumn", "sundisc", "torch", "bust", "banner"],
		"sky": ["3a90d8", "ffe8b8"], "sun": ["fff0c8", 1.5], "ambient": "e8d0b0", "stars": 0.0, "ground": "sand", "ground_tint": "ffffff", "far": "dunes", "far_col": "e0a860",
		"tall": ["pyramid", "palm", "palm", "obelisk"], "air": "dust"},
	{"name": "Storm Lighthouse", "shape": "round", "favor": 3, "mix": {}, "wind": 1.0,
		"wall": "light", "wall_tint": "ffffff", "ledge": "plank", "ledge_tint": "c8c0b8", "band": "3c4654", "edge": "ffffff", "win": "ffe87a",
		"style": {"th": 0.32, "lip": 0.0, "foot": "strut", "trim": "rail"}, "decor": ["porthole", "porthole", "lifebuoy", "lantern", "rope"],
		"sky": ["28323e", "8a9aa8"], "sun": ["d8e8f8", 1.05], "ambient": "a8b8c8", "stars": 0.0, "ground": "water", "ground_tint": "1c4a5c", "far": "sea", "far_col": "5a6a78",
		"tall": ["searock", "searock", "sailboat"], "air": "rain", "tip": "Gusts push the ball. The arrows show which way it will blow."},
	{"name": "Giant Dam", "shape": "dam", "favor": -2, "mix": {"belt": 0.10, "lift": 0.08},
		"wall": "dam", "wall_tint": "ffffff", "ledge": "tread", "ledge_tint": "ffe48a", "band": "f0b830", "edge": "ffcc30", "win": "8affe0",
		"style": {"th": 0.34, "lip": 0.0, "foot": "strut", "trim": "rail"}, "decor": ["waterjet", "pipe", "gauge", "hatch", "warnsign"],
		"sky": ["3a88d0", "d8f0f8"], "sun": ["fffaf0", 1.35], "ambient": "c0d0d8", "stars": 0.0, "ground": "water", "ground_tint": "2a8aa0", "far": "peaks", "far_col": "7aa0a8",
		"tall": ["pine", "pine", "rockspire"], "air": "mist", "tip": "Belts carry you along: jump before the end."},
	{"name": "Crystal Cave", "shape": "well", "favor": 6, "mix": {"ice": 0.08},
		"wall": "crystal", "wall_tint": "ffffff", "ledge": "tile", "ledge_tint": "cfc8ff", "band": "40388a", "edge": "d0d8ff", "win": "ff6aff",
		"style": {"th": 0.5, "lip": 0.0, "foot": "corbel"}, "decor": ["gems", "gems", "gems", "mushrooms", "lantern"],
		"sky": ["241a68", "5a3ad0"], "sun": ["c8c0ff", 0.9], "ambient": "c0b0ff", "stars": 0.0, "ground": "water", "ground_tint": "3a2ab0", "far": "none", "far_col": "2a2068",
		"tall": [], "air": "sparks"},
	{"name": "Star Station", "shape": "round", "spin": true, "favor": 9, "mix": {"belt": 0.12},
		"wall": "station", "wall_tint": "ffffff", "ledge": "tread", "ledge_tint": "d0dcf0", "band": "4a5a80", "edge": "7af0ff", "win": "7af0ff", "glow": "5ae8ff",
		"style": {"th": 0.30, "lip": 0.05, "foot": "none", "trim": "neon"}, "decor": ["hatch", "dish", "neon", "gauge", "solar"],
		"sky": ["020314", "1a1450"], "sun": ["e8f0ff", 1.4], "ambient": "8898d0", "stars": 1.6, "ground": "none", "ground_tint": "ffffff", "far": "space", "far_col": "3a2a8a",
		"tall": ["planet", "asteroid", "asteroid", "satellite"], "air": ""},
	{"name": "Tree of Ages", "shape": "round", "favor": 4, "mix": {}, "drop": ["acorn", 0.4],
		"wall": "bark", "wall_tint": "ffffff", "ledge": "plank", "ledge_tint": "ffffff", "band": "5a3820", "edge": "ffe8a0", "win": "ffe070",
		"style": {"th": 0.30, "lip": 0.0, "foot": "strut", "trim": "moss"}, "decor": ["mushrooms", "mushrooms", "branch", "branch", "treedoor", "lantern", "vines"],
		"sky": ["4a9ad8", "ffe8b0"], "sun": ["fff0c0", 1.4], "ambient": "c8d8a8", "stars": 0.0, "ground": "grass", "ground_tint": "c0e090", "far": "forest", "far_col": "5a9a58",
		"tall": ["gianttree", "gianttree", "jungle", "bigshroom"], "air": "leaves"},
	{"name": "Building Site", "shape": "ell", "favor": 8, "mix": {"lift": 0.12, "belt": 0.08}, "drop": ["bucket", 0.4],
		"wall": "cinder", "wall_tint": "ffffff", "ledge": "plank", "ledge_tint": "ffe8b8", "band": "f0b020", "edge": "ffffff", "win": "ffd060",
		"style": {"th": 0.22, "lip": 0.0, "foot": "strut", "trim": "scaffold"}, "decor": ["emptywindow", "emptywindow", "worklamp", "warnsign", "rebar", "tarp"],
		"sky": ["4a9ae0", "e8f0f0"], "sun": ["fff8e8", 1.4], "ambient": "c8ccd8", "stars": 0.0, "ground": "sand", "ground_tint": "d8b890", "far": "city", "far_col": "8aa0b8",
		"tall": ["crane", "crane", "house", "frame"], "air": ""},
	{"name": "Cloud Temple", "shape": "oct", "favor": 7, "mix": {"cloud": 0.10}, "wind": 0.7,
		"wall": "marble", "wall_tint": "ffffff", "ledge": "marble", "ledge_tint": "ffffff", "band": "e8b84a", "edge": "ffffff", "win": "8ad8ff",
		"style": {"th": 0.45, "lip": 0.05, "foot": "corbel"}, "decor": ["halfcolumn", "halfcolumn", "banner", "sundisc", "vines"],
		"sky": ["3a80e0", "ffe0e8"], "sun": ["fff8e0", 1.35], "ambient": "d0d0f0", "stars": 0.0, "ground": "clouds", "ground_tint": "ffffff", "far": "none", "far_col": "ffffff",
		"tall": ["floatisle", "floatisle", "column"], "air": ""},
	{"name": "Golden Summit", "shape": "round", "spin": true, "favor": -2, "mix": {"lift": 0.08, "belt": 0.05}, "wind": 0.5,
		"wall": "gold", "wall_tint": "ffffff", "ledge": "tile", "ledge_tint": "ffe08a", "band": "c08a28", "edge": "fff8d8", "win": "ffffff",
		"style": {"th": 0.5, "lip": 0.08, "foot": "corbel"}, "decor": ["sundisc", "banner", "lantern", "torch", "halfcolumn"],
		"sky": ["e87a50", "ffe8a0"], "sun": ["ffe8b0", 1.4], "ambient": "f0c8a0", "stars": 0.0, "ground": "clouds", "ground_tint": "ffd8b0", "far": "peaks", "far_col": "d88a60",
		"tall": ["floatisle", "keep", "rockspire"], "air": "sparks"},
]

static func index_of(lv: int) -> int:
	return int((maxi(1, lv) - 1) / LEVELS)

static func of(lv: int) -> Dictionary:
	return LIST[index_of(lv) % LIST.size()]

## Every second time round the places it is night there.
static func night(lv: int) -> bool:
	return int(index_of(lv) / LIST.size()) % 2 == 1

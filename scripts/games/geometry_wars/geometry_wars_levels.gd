extends RefCounted

## Every way to play, as data: the classic modes and the campaign's levels
## share one format, read by geometry_wars_game.gd.
##
##   map     [w, h] in grid squares, before MAP_SCALE (the view shows 19
##           squares top to bottom, so most maps are bigger than the screen
##           and the camera follows; the tiny ones stay tiny)
##   lives   0 = unlimited (Deadline)       bombs   at the start (0 = none)
##   bomb_every / life_every   points to the first extra bomb / life (0 = never);
##                             each later one costs more (game EXTRA_GROWTH)
##   time    seconds on the clock (0 = none). Time Attack ends when it runs
##           out; a campaign "survive" level is cleared then and goes on
##           (overtime) until you run out of lives or tap Finish
##   goal    "endless" (classic) | "survive" | "kills" n | "boss" (Boss Rush)
##   gun     false = Pacifism (no shooting)
##   king    true = you can only shoot inside a zone, enemies can't enter one
##   gates   [every s, max on the map]: gates keep appearing
##   waves   [every s at the start, every s at the end]: walls of rockets
##   spawn   "ramp" (Evolved's table, growing with time) or {type: weight}
##   rate    [interval at the start, at the end, seconds to get there]
##   events  [[at s, repeat every s (0 = once), what, arg, n]...] where what is
##           horde (mayflies/protons from a corner), cluster (a pack at an edge
##           spot), ring (around the player), line (rockets), wall (rocket wall,
##           arg = gap), nufo, ufo, spawn (n of a type), gates / golden, boss
##           (arg = kind, n = its tier: 1 the first boss .. 8 the last; bosses
##           grow bigger and stronger with it, Bosses header)
##   rank    how a campaign level is starred (owner 2026-12-18: "stars based on time,
##           OR score, not both, for each mission", switching back and forth):
##             "time"   survive: ★ = the clock (stars[0] s), then keep going:
##                      ★★ / ★★★ at stars[1] / stars[2] seconds survived in all
##             "score"  no clock: ★ ★★ ★★★ at stars[0..2] points; ★ clears it,
##                      then it goes on until you run out of lives or tap Finish
##             "boss"   no clock: killing every boss ends the level (★); ★★ / ★★★
##                      if they all die within stars[1] / stars[2] seconds
##           (Before: every level after 2 was "survive the clock", stars by points
##           [★★, ★★★]; the boss levels went on after the kill until the clock ran out.)
##   stars   the three marks for the level's rank (above)
##   hint    a line shown at the start (the first levels teach the controls)
##   grid    the world's colour
##
## The campaign (owner, 2026-10-07): levels 1 and 2 teach flying, then
## bombs; from level 3 every level is "survive the clock", and the stars are
## points -- the clock running out clears the level, but the swarm keeps
## coming and every point still counts toward ★★ / ★★★. Every sixth level
## has a boss; beating it (not just outlasting it) opens a classic mode
## (MODE_UNLOCK), and the first one also the first familiar.
## 2026-12-19 (owner: "more levels between each boss", the ones just before a boss
## "somewhat related to the boss"): 72 levels, eight before each of the eight bosses,
## the last three of each eight using that boss's minions and tricks (its hint says
## so). One world per boss. Saves from the 40-level campaign move over (OLD_TO_NEW).

const WORLDS := [
	{"name": "Neon Shallows", "grid": Color(0.18, 0.4, 0.9)},
	{"name": "Pink Nebula", "grid": Color(0.75, 0.2, 0.75)},
	{"name": "Acid Fields", "grid": Color(0.3, 0.8, 0.25)},
	{"name": "Solar Forge", "grid": Color(0.95, 0.5, 0.15)},
	{"name": "Void Core", "grid": Color(0.5, 0.3, 1.0)},
	{"name": "Underworld", "grid": Color(1.0, 0.2, 0.3)},
	{"name": "The Abyss", "grid": Color(0.25, 0.4, 1.0)},
	{"name": "Crimson Throne", "grid": Color(1.0, 0.35, 0.6)},
]
const LEVELS_PER_WORLD := 6  # unused since 2026-12-19: a world ends at its boss (world_of)
## Every map but the deliberately tiny ones is this much bigger than written.
const MAP_SCALE := 1.5
const TINY_MAP := 22
## The Underworld is world 6, opened by clearing the Warden (was level 31 of 40).
const ULTIMATE_FIRST := 46
## The 40-level campaign's ids in the 72-level one (2026-12-19), for old saves.
const OLD_TO_NEW := {1: 1, 2: 2, 3: 3, 4: 4, 5: 5, 6: 9, 7: 10, 8: 11, 9: 12, 10: 13, 11: 14, 12: 18,
	13: 19, 14: 20, 15: 21, 16: 22, 17: 23, 18: 27, 19: 28, 20: 29, 21: 30, 22: 31, 23: 32, 24: 36,
	25: 37, 26: 38, 27: 39, 28: 40, 29: 41, 30: 45, 31: 46, 32: 47, 33: 54, 34: 55, 35: 63, 36: 60,
	37: 64, 38: 65, 39: 66, 40: 72}

## The classic modes and the campaign level whose boss opens each one
## (owner, 2026-10-07: only Endless and the Campaign at first; beating a
## boss unlocks a mode). Endless is always open.
const MODE_UNLOCK := {"deadline": 9, "pacifism": 18, "waves": 27, "king": 36, "claustro": 45, "bossrush": 72}
# Was {"deadline": 6, "pacifism": 12, "waves": 18, "king": 24, "claustro": 30, "bossrush": 40} (40 levels).
const MODE_ORDER := ["deadline", "pacifism", "waves", "king", "claustro", "bossrush"]
const MODE_ICONS := {"evolved": "💀", "deadline": "⏱", "pacifism": "✋", "king": "🕯", "waves": "🐃", "claustro": "⚰", "bossrush": "☠"}

const CLASSIC := {
	"evolved": {"title": "Endless", "map": [48, 30], "lives": 3, "bombs": 3, "bomb_every": 20000, "life_every": 100000,
		"goal": "endless", "spawn": "ramp", "rate": [1.8, 0.55, 90.0], "stat": "Best score"},
	"deadline": {"title": "Time Attack", "map": [44, 28], "lives": 0, "bombs": 0, "time": 180, "goal": "endless",
		"spawn": "ramp", "rate": [1.2, 0.4, 70.0], "ramp_speed": 1.6, "stat": "Best score (Time Attack)"},
	"pacifism": {"title": "Unarmed", "map": [40, 26], "lives": 1, "bombs": 0, "gun": false, "goal": "endless",
		"spawn": {}, "rate": [99.0, 99.0, 1.0], "gates": [1.5, 9],
		"events": [[2.0, 2.4, "cluster", "grunt", 6], [40.0, 9.0, "horde", "grunt", 8]], "stat": "Best score (Unarmed)"},
	"king": {"title": "Sanctuary", "map": [44, 28], "lives": 3, "bombs": 0, "king": true, "goal": "endless",
		"spawn": "ramp", "rate": [1.5, 0.5, 90.0], "stat": "Best score (Sanctuary)"},
	"waves": {"title": "Stampede", "map": [48, 26], "lives": 1, "bombs": 3, "bomb_every": 15000, "goal": "endless",
		"spawn": {}, "rate": [99.0, 99.0, 1.0], "waves": [6.0, 2.2],
		"events": [[3.0, 4.5, "line", "", 5]], "stat": "Best score (Stampede)"},
	"claustro": {"title": "Coffin", "map": [22, 13], "lives": 3, "bombs": 3, "bomb_every": 15000, "goal": "endless",
		"spawn": "ramp", "rate": [1.0, 0.35, 70.0], "stat": "Best score (Coffin)"},
	# One boss after another, each a tier bigger (the Gravity Lord, the
	# hardest for the owner, comes late).
	"bossrush": {"title": "Boss Rush", "map": [44, 28], "lives": 3, "bombs": 3, "bomb_every": 40000, "goal": "boss",
		"spawn": {"grunt": 3, "wanderer": 2, "weaver": 1}, "rate": [3.0, 2.0, 60.0],
		"events": [[1.0, 0, "boss", "queen", 1]],
		"rush": [["serpent", 2], ["scorpion", 3], ["titan", 4], ["watcher", 5], ["warden", 6], ["lord", 7]],
		"stat": "Best score (Boss Rush)"},
}

## The campaign. Ids are 1..72; LEVELS[i - 1] is level i.
const LEVELS := [
	# --- World 1: Neon Shallows ---
	{"name": "First Light", "map": [30, 19], "goal": "kills", "n": 30, "bombs": 0,
		"spawn": {"grunt": 3, "wanderer": 4}, "rate": [1.7, 1.1, 60.0], "rank": "score", "stars": [360, 1200, 1800],
		"hint": "Left stick: fly · Right stick: aim and fire"},
	{"name": "First Blast", "map": [32, 20], "goal": "kills", "n": 60,
		"spawn": {"grunt": 4, "wanderer": 2, "duck": 2}, "rate": [1.4, 0.9, 60.0],
		"events": [[9.0, 14.0, "ring", "grunt", 10]], "rank": "score", "stars": [2700, 9000, 14000],
		"hint": "💣 Surrounded? Tap the red bar: a bomb clears the screen"},
	{"name": "Wander Lust", "map": [34, 20], "time": 60, "goal": "survive",
		"spawn": {"wanderer": 5, "grunt": 2, "weaver": 1}, "rate": [1.2, 0.7, 60.0],
		"events": [[10.0, 15.0, "ring", "wanderer", 10]], "rank": "time", "stars": [60, 80, 100],
		"hint": "When the clock runs out, keep going: the longer you last, the more stars"},
	{"name": "Seal Keeper", "map": [34, 22], "time": 70, "goal": "survive",
		"spawn": {"grunt": 4, "wanderer": 2}, "rate": [1.4, 0.8, 60.0], "gates": [3.0, 5], "rank": "score", "stars": [20000, 65000, 160000],
		"hint": "Fly through the middle of a seal to blow up everything near it"},
	{"name": "Spin Cycle", "map": [36, 22], "time": 75, "goal": "survive",
		"spawn": {"spinner": 3, "weaver": 2, "grunt": 2}, "rate": [1.5, 0.75, 70.0],
		"events": [[20.0, 16.0, "horde", "mayfly", 14]], "rank": "score", "stars": [84000, 280000, 660000]},
	{"name": "Hatchlings", "map": [36, 22], "rank": "score", "stars": [100000, 330000, 780000],
		"spawn": {"grunt": 4, "weaver": 2}, "rate": [1.4, 0.75, 70.0],
		"events": [[6.0, 10.0, "cluster", "grunt", 6]]},
	{"name": "Masked Ball", "map": [36, 22], "rank": "time", "stars": [75, 100, 125],
		"spawn": {"weaver": 4, "grunt": 2, "spinner": 1}, "rate": [1.3, 0.7, 70.0],
		"events": [[8.0, 12.0, "ring", "weaver", 8]]},
	{"name": "Royal Guard", "map": [36, 24], "rank": "score", "stars": [130000, 430000, 1000000],
		"spawn": {"grunt": 3, "weaver": 2, "spinner": 2}, "rate": [1.2, 0.65, 70.0],
		"events": [[5.0, 9.0, "ring", "grunt", 10], [20.0, 15.0, "cluster", "spinner", 4]],
		"hint": "The Hive Queen hatches all of these: learn them here"},
	{"name": "Hive Queen", "map": [36, 24], "time": 90, "goal": "survive",
		"spawn": {"grunt": 2, "wanderer": 2}, "rate": [3.0, 2.2, 60.0],
		"events": [[1.5, 0, "boss", "queen", 1]], "rank": "boss", "stars": [0, 90, 55]},
	# --- World 2: Pink Nebula ---
	{"name": "Peace Talks", "map": [34, 22], "time": 60, "goal": "survive", "gun": false, "bombs": 0,
		"spawn": {}, "rate": [99.0, 99.0, 1.0], "gates": [1.6, 8],
		"events": [[2.0, 2.6, "cluster", "grunt", 5]], "rank": "score", "stars": [3900, 13000, 32000]},
	{"name": "Rocket Rain", "map": [44, 24], "time": 75, "goal": "survive",
		"spawn": {"grunt": 2, "wanderer": 2}, "rate": [2.0, 1.2, 60.0],
		"events": [[3.0, 3.5, "line", "", 5], [20.0, 12.0, "wall", "4", 0]], "rank": "time", "stars": [75, 100, 125]},
	{"name": "Snake Pit", "map": [40, 26], "time": 75, "goal": "survive",
		"spawn": {"snake": 3, "grunt": 3, "duck": 1}, "rate": [1.4, 0.8, 70.0], "rank": "score", "stars": [45000, 150000, 380000]},
	{"name": "Soul Rush", "map": [40, 26], "time": 80, "goal": "survive",
		"spawn": {"grunt": 3, "wanderer": 3, "gear": 1, "weaver": 1}, "rate": [1.1, 0.55, 60.0], "rank": "score", "stars": [28000, 95000, 240000]},
	{"name": "Holy Ground", "map": [40, 26], "time": 80, "goal": "survive", "king": true, "bombs": 0,
		"spawn": {"grunt": 4, "weaver": 2, "spinner": 1}, "rate": [1.3, 0.6, 70.0], "rank": "time", "stars": [80, 105, 135]},
	{"name": "Shed Skin", "map": [40, 26], "rank": "time", "stars": [80, 105, 135],
		"spawn": {"snake": 2, "duck": 2, "grunt": 2}, "rate": [1.3, 0.7, 70.0]},
	{"name": "Bone Nest", "map": [40, 26], "rank": "score", "stars": [60000, 200000, 500000],
		"spawn": {"snake": 3, "grunt": 2}, "rate": [1.2, 0.6, 70.0],
		"events": [[10.0, 12.0, "cluster", "snake", 3]]},
	{"name": "Coils", "map": [40, 26], "rank": "time", "stars": [85, 115, 140],
		"spawn": {"snake": 4, "duck": 2}, "rate": [1.1, 0.55, 70.0],
		"events": [[15.0, 15.0, "ring", "duck", 8]],
		"hint": "The Serpent King is one long snake: shoot its body away"},
	{"name": "Serpent King", "map": [40, 26], "time": 100, "goal": "survive",
		"spawn": {"grunt": 2, "duck": 2}, "rate": [3.0, 2.2, 60.0],
		"events": [[1.5, 0, "boss", "serpent", 2]], "rank": "boss", "stars": [0, 100, 60]},
	# --- World 3: Acid Fields ---
	{"name": "Event Horizon", "map": [44, 28], "time": 80, "goal": "survive",
		"spawn": {"grunt": 3, "wanderer": 3, "spinner": 1}, "rate": [1.2, 0.6, 70.0],
		"events": [[4.0, 14.0, "spawn", "well", 2]], "rank": "score", "stars": [120000, 410000, 1000000]},
	{"name": "Mine Field", "map": [44, 28], "time": 80, "goal": "survive",
		"spawn": {"layer": 2, "grunt": 4, "weaver": 1}, "rate": [1.1, 0.55, 70.0], "rank": "time", "stars": [80, 105, 135]},
	{"name": "Rhino Charge", "map": [44, 26], "time": 75, "goal": "survive",
		"spawn": {"repulsor": 2, "grunt": 3, "wanderer": 2}, "rate": [1.5, 0.8, 70.0], "rank": "score", "stars": [130000, 430000, 1100000]},
	{"name": "Tight Squeeze", "map": [20, 12], "time": 70, "goal": "survive",
		"spawn": {"grunt": 4, "wanderer": 2, "weaver": 2, "spinner": 1}, "rate": [1.0, 0.45, 60.0], "rank": "time", "stars": [70, 95, 115]},
	{"name": "Saucer Storm", "map": [48, 28], "time": 85, "goal": "survive",
		"spawn": {"grunt": 3, "neutron": 2}, "rate": [1.3, 0.7, 60.0],
		"events": [[4.0, 10.0, "nufo", "", 9], [30.0, 25.0, "ufo", "", 1]], "rank": "score", "stars": [240000, 810000, 2000000]},
	{"name": "Web Spinners", "map": [44, 28], "rank": "score", "stars": [140000, 460000, 1150000],
		"spawn": {"layer": 3, "grunt": 3}, "rate": [1.1, 0.55, 70.0]},
	{"name": "Bone Stampede", "map": [44, 26], "rank": "time", "stars": [85, 115, 140],
		"spawn": {"repulsor": 3, "grunt": 2, "layer": 1}, "rate": [1.3, 0.7, 70.0]},
	{"name": "Red Sands", "map": [44, 28], "rank": "score", "stars": [180000, 600000, 1500000],
		"spawn": {"layer": 2, "repulsor": 2, "wanderer": 3}, "rate": [1.0, 0.5, 70.0],
		"events": [[10.0, 14.0, "cluster", "layer", 3]],
		"hint": "The Bone Scorpion sends spiders and marks its strikes in red: keep moving"},
	{"name": "Bone Scorpion", "map": [44, 28], "time": 100, "goal": "survive",
		"spawn": {"grunt": 2, "wanderer": 2}, "rate": [3.0, 2.0, 60.0],
		"events": [[1.5, 0, "boss", "scorpion", 3]], "rank": "boss", "stars": [0, 100, 60],
		"hint": "Break both claws, then hit the stinger while the tail whips; the head last"},
	# --- World 4: Solar Forge ---
	{"name": "Golden Hour", "map": [44, 28], "time": 85, "goal": "survive",
		"spawn": {"grunt": 4, "spinner": 1, "weaver": 1}, "rate": [1.1, 0.6, 60.0], "gates": [3.0, 5],
		"events": [[6.0, 9.0, "golden", "", 1]], "rank": "score", "stars": [170000, 560000, 1400000]},
	{"name": "Full Spectrum", "map": [48, 30], "time": 90, "goal": "survive",
		"spawn": "ramp", "ramp_speed": 1.6, "rate": [1.2, 0.5, 80.0], "rank": "score", "stars": [330000, 1100000, 2800000]},
	{"name": "Wall of Fire", "map": [48, 26], "time": 80, "goal": "survive",
		"spawn": {"grunt": 2}, "rate": [2.5, 1.5, 60.0], "waves": [5.5, 2.5], "rank": "time", "stars": [80, 105, 135]},
	{"name": "Empty Hands", "map": [44, 28], "time": 80, "goal": "survive", "gun": false, "bombs": 0,
		"spawn": {}, "rate": [99.0, 99.0, 1.0], "gates": [1.3, 9],
		"events": [[2.0, 2.0, "cluster", "grunt", 6], [30.0, 10.0, "horde", "grunt", 8]], "rank": "score", "stars": [7500, 25000, 60000]},
	{"name": "Proton Storm", "map": [44, 28], "time": 90, "goal": "survive",
		"spawn": {"spinner": 3, "grunt": 3, "weaver": 2}, "rate": [1.0, 0.5, 60.0],
		"events": [[5.0, 12.0, "spawn", "well", 2], [15.0, 15.0, "horde", "proton", 8]], "rank": "time", "stars": [90, 120, 150]},
	{"name": "Stone Garden", "map": [44, 28], "rank": "time", "stars": [85, 115, 140], "walls": "ring",
		"spawn": {"grunt": 4, "wanderer": 2}, "rate": [1.1, 0.6, 70.0],
		"events": [[5.0, 8.0, "line", "", 5]],
		"hint": "Shots can't pass the walls: duck behind them"},
	{"name": "Eyes Everywhere", "map": [44, 28], "rank": "score", "stars": [250000, 830000, 2100000],
		"spawn": {"grunt": 6, "weaver": 1}, "rate": [0.9, 0.45, 70.0],
		"events": [[5.0, 10.0, "horde", "grunt", 10]]},
	{"name": "Line of Sight", "map": [44, 28], "rank": "score", "stars": [300000, 1000000, 2500000], "walls": "ring",
		"spawn": {"grunt": 3, "neutron": 2}, "rate": [1.0, 0.5, 70.0], "waves": [6.0, 3.0],
		"hint": "The Watcher's beam stops at walls and tombstones: practise hiding"},
	{"name": "The Watcher", "map": [44, 28], "time": 110, "goal": "survive",
		"spawn": {"grunt": 2, "weaver": 1}, "rate": [3.0, 2.0, 60.0],
		"events": [[1.5, 0, "boss", "watcher", 4]], "rank": "boss", "stars": [0, 110, 65],
		"hint": "The Watcher's beam can't pass the tombstones: hide behind one"},
	# --- World 5: Void Core ---
	{"name": "Chaos Theory", "map": [52, 32], "time": 100, "goal": "survive",
		"spawn": "ramp", "ramp_speed": 2.2, "rate": [1.0, 0.4, 80.0], "rank": "score", "stars": [1900000, 6300000, 16000000]},
	{"name": "Last Rites", "map": [44, 28], "time": 90, "goal": "survive", "king": true, "bombs": 0,
		"spawn": {"grunt": 3, "repulsor": 1, "weaver": 2, "spinner": 1}, "rate": [1.2, 0.5, 80.0], "rank": "time", "stars": [90, 120, 150]},
	{"name": "Hornet Nest", "map": [48, 30], "time": 90, "goal": "survive",
		"spawn": {"snake": 2, "gear": 1, "grunt": 3}, "rate": [1.1, 0.5, 70.0],
		"events": [[3.0, 7.0, "horde", "mayfly", 18]], "rank": "score", "stars": [220000, 720000, 1800000]},
	{"name": "Shrinking Room", "map": [18, 11], "time": 80, "goal": "survive",
		"spawn": {"spinner": 2, "weaver": 3, "grunt": 3, "neutron": 1}, "rate": [0.9, 0.4, 70.0], "rank": "time", "stars": [80, 105, 135]},
	{"name": "Seal Storm", "map": [48, 30], "time": 95, "goal": "survive",
		"spawn": "ramp", "ramp_speed": 1.5, "rate": [1.1, 0.5, 80.0], "gates": [2.0, 7],
		"events": [[10.0, 12.0, "golden", "", 1]], "rank": "score", "stars": [1500000, 5100000, 13000000]},
	{"name": "Four Corners", "map": [48, 30], "rank": "score", "stars": [400000, 1300000, 3300000],
		"spawn": {"grunt": 3, "weaver": 2}, "rate": [1.1, 0.5, 80.0],
		"events": [[3.0, 8.0, "cluster", "spinner", 4], [6.0, 8.0, "cluster", "grunt", 6]]},
	{"name": "Crystal Seals", "map": [48, 30], "rank": "time", "stars": [95, 125, 160],
		"spawn": {"grunt": 3, "spinner": 2, "weaver": 2}, "rate": [1.0, 0.45, 80.0], "gates": [2.0, 7],
		"events": [[8.0, 10.0, "golden", "", 1]]},
	{"name": "Siege", "map": [48, 30], "rank": "score", "stars": [500000, 1700000, 4200000],
		"spawn": {"repulsor": 2, "neutron": 2, "grunt": 3}, "rate": [1.0, 0.45, 80.0], "waves": [7.0, 3.5],
		"hint": "The Warden's shield drops when its four corner crystals break"},
	{"name": "The Warden", "map": [48, 30], "time": 120, "goal": "survive",
		"spawn": {"grunt": 2, "wanderer": 2}, "rate": [3.0, 2.2, 60.0],
		"events": [[1.5, 0, "boss", "warden", 5]], "rank": "boss", "stars": [0, 120, 70],
		"hint": "Break the four crystals in the corners to drop the Warden's shield"},
	# --- World 6: Underworld ---
	{"name": "Overdrive", "map": [56, 34], "time": 90, "goal": "survive", "lives": 2,
		"spawn": "ramp", "ramp_speed": 3.0, "rate": [0.8, 0.32, 70.0], "rank": "time", "stars": [90, 120, 150]},
	{"name": "Silent Running", "map": [44, 28], "time": 70, "goal": "survive", "gun": false, "bombs": 0, "lives": 3,
		"spawn": {}, "rate": [99.0, 99.0, 1.0], "gates": [1.2, 9],
		"events": [[1.5, 2.0, "cluster", "grunt", 6], [20.0, 10.0, "horde", "grunt", 8]], "rank": "score", "stars": [10000, 35000, 90000]},
	{"name": "Grave Dance", "map": [48, 30], "rank": "score", "stars": [600000, 2000000, 5000000], "lives": 2,
		"spawn": {"weaver": 3, "duck": 2, "wanderer": 3}, "rate": [0.9, 0.45, 70.0],
		"events": [[8.0, 12.0, "ring", "wanderer", 12]]},
	{"name": "Hell Fire", "map": [48, 26], "rank": "time", "stars": [90, 120, 150], "lives": 2,
		"spawn": {"grunt": 3}, "rate": [2.0, 1.2, 60.0], "waves": [4.5, 2.0]},
	{"name": "Phantom Hour", "map": [48, 30], "rank": "score", "stars": [700000, 2300000, 5800000], "lives": 2,
		"spawn": {"grunt": 3, "neutron": 2}, "rate": [1.0, 0.5, 70.0],
		"events": [[3.0, 8.0, "nufo", "", 10], [25.0, 20.0, "ufo", "", 1]]},
	{"name": "Iron Rain", "map": [48, 30], "rank": "time", "stars": [95, 125, 160], "lives": 2,
		"spawn": {"grunt": 2, "spinner": 2}, "rate": [1.2, 0.6, 70.0],
		"events": [[3.0, 3.0, "line", "", 6], [15.0, 10.0, "wall", "4", 0]]},
	{"name": "Ricochet", "map": [44, 28], "rank": "score", "stars": [800000, 2600000, 6500000], "lives": 2,
		"spawn": {"neutron": 3, "grunt": 3, "spinner": 1}, "rate": [1.0, 0.5, 70.0],
		"events": [[10.0, 12.0, "ring", "neutron", 8]]},
	{"name": "Heavy Metal", "map": [52, 32], "rank": "score", "stars": [2200000, 7300000, 18000000], "lives": 2,
		"spawn": "ramp", "ramp_speed": 2.5, "rate": [0.9, 0.4, 80.0],
		"hint": "The Titan's guns go first, then its core: watch it charge"},
	{"name": "Titan", "map": [44, 28], "time": 110, "goal": "survive", "lives": 3,
		"spawn": {"grunt": 2, "weaver": 1}, "rate": [3.0, 2.0, 60.0],
		"events": [[1.5, 0, "boss", "titan", 6]], "rank": "boss", "stars": [0, 110, 65]},
	# --- World 7: The Abyss ---
	{"name": "Hunters", "map": [48, 30], "time": 90, "goal": "survive", "lives": 2,
		"spawn": {"weaver": 3, "repulsor": 2, "spinner": 3, "grunt": 2}, "rate": [1.0, 0.55, 70.0], "rank": "time", "stars": [90, 120, 150]},
	{"name": "Shadow Pack", "map": [48, 30], "rank": "score", "stars": [800000, 2600000, 6500000], "lives": 2,
		"spawn": {"weaver": 3, "snake": 2, "grunt": 3}, "rate": [0.95, 0.45, 70.0]},
	{"name": "Tight Spot", "map": [20, 12], "rank": "time", "stars": [80, 105, 135], "lives": 2,
		"spawn": {"grunt": 4, "spinner": 2, "weaver": 2, "neutron": 1}, "rate": [0.9, 0.4, 60.0]},
	{"name": "Peace in Pieces", "map": [44, 28], "rank": "score", "stars": [12000, 40000, 100000], "gun": false, "bombs": 0,
		"spawn": {}, "rate": [99.0, 99.0, 1.0], "gates": [1.1, 10],
		"events": [[1.5, 1.8, "cluster", "grunt", 7], [15.0, 9.0, "horde", "grunt", 9]]},
	{"name": "Sanctum", "map": [44, 28], "rank": "time", "stars": [100, 135, 165], "king": true, "bombs": 0, "lives": 2,
		"spawn": {"grunt": 3, "repulsor": 2, "weaver": 2}, "rate": [1.0, 0.45, 80.0]},
	{"name": "Black Hole Sun", "map": [48, 30], "time": 90, "goal": "survive", "lives": 2,
		"spawn": {"grunt": 3, "spinner": 2, "wanderer": 2}, "rate": [0.9, 0.45, 70.0],
		"events": [[3.0, 9.0, "spawn", "well", 3], [12.0, 12.0, "horde", "proton", 10]], "rank": "time", "stars": [90, 120, 150]},
	{"name": "Gravity Well", "map": [48, 30], "rank": "score", "stars": [900000, 3000000, 7500000], "lives": 2,
		"spawn": {"grunt": 3, "wanderer": 3}, "rate": [1.0, 0.5, 70.0],
		"events": [[2.0, 7.0, "spawn", "well", 3]]},
	{"name": "Event Storm", "map": [48, 30], "rank": "time", "stars": [95, 125, 160], "lives": 2,
		"spawn": {"spinner": 2, "grunt": 3}, "rate": [0.9, 0.45, 70.0],
		"events": [[2.0, 6.0, "spawn", "well", 2], [10.0, 10.0, "horde", "proton", 12]],
		"hint": "The Gravity Lord pulls you in: fight the pull, never fly with it"},
	{"name": "Gravity Lord", "map": [44, 28], "time": 110, "goal": "survive", "lives": 3,
		"spawn": {"grunt": 2, "wanderer": 2}, "rate": [3.0, 2.0, 60.0],
		"events": [[1.5, 0, "boss", "lord", 7]], "rank": "boss", "stars": [0, 110, 65]},
	# --- World 8: Crimson Throne ---
	{"name": "Minefield II", "map": [52, 30], "time": 100, "goal": "survive", "lives": 2,
		"spawn": {"layer": 3, "grunt": 3, "spinner": 1}, "rate": [0.9, 0.45, 70.0],
		"events": [[5.0, 8.0, "nufo", "", 10]], "rank": "score", "stars": [930000, 3100000, 7800000]},
	{"name": "Crown of Thorns", "map": [44, 28], "time": 100, "goal": "survive", "king": true, "bombs": 0, "lives": 2,
		"spawn": {"grunt": 3, "weaver": 2, "spinner": 2}, "rate": [1.0, 0.45, 80.0], "waves": [8.0, 4.0], "rank": "time", "stars": [100, 135, 165]},
	{"name": "Golden Gauntlet", "map": [52, 32], "time": 100, "goal": "survive", "lives": 2,
		"spawn": "ramp", "ramp_speed": 2.5, "rate": [0.9, 0.4, 80.0], "gates": [3.0, 5],
		"events": [[4.0, 5.0, "golden", "", 1]], "rank": "score", "stars": [2200000, 7400000, 19000000]},
	{"name": "Last Stand", "map": [52, 32], "rank": "time", "stars": [100, 135, 165], "lives": 2,
		"spawn": "ramp", "ramp_speed": 2.8, "rate": [0.85, 0.35, 80.0]},
	{"name": "Specters", "map": [48, 30], "rank": "score", "stars": [1000000, 3300000, 8300000], "lives": 2,
		"spawn": {"grunt": 3, "weaver": 2}, "rate": [1.0, 0.5, 70.0],
		"events": [[3.0, 6.0, "nufo", "", 12]]},
	{"name": "Ring of Stone", "map": [52, 32], "rank": "time", "stars": [100, 135, 165], "lives": 3, "walls": "ring",
		"spawn": {"grunt": 4}, "rate": [1.0, 0.5, 70.0],
		"events": [[6.0, 8.0, "cluster", "grunt", 5]]},
	{"name": "Corner Crystals", "map": [52, 32], "rank": "score", "stars": [900000, 3000000, 7500000], "lives": 3, "walls": "ring",
		"spawn": {"grunt": 3, "weaver": 2}, "rate": [1.0, 0.5, 70.0], "gates": [2.5, 6],
		"events": [[4.0, 7.0, "cluster", "grunt", 5]]},
	{"name": "Eye of the Storm", "map": [52, 32], "rank": "time", "stars": [110, 145, 180], "lives": 3, "walls": "ring",
		"spawn": {"grunt": 4, "neutron": 1}, "rate": [0.9, 0.45, 70.0],
		"events": [[5.0, 6.0, "cluster", "grunt", 5], [10.0, 5.0, "line", "", 5]],
		"hint": "Next: two bosses at once. Use the walls"},
	# Nerfed (owner, 2026-12-18: "super hard"): both bosses tier 8 -> 6, the Warden
	# joins at 40 s (was 25 s), 4 lives (was 3), stars 20% lower (fewer minions, fewer
	# points). Before: "lives": 3, events [1.5 watcher 8] [25.0 warden 8], stars [600000, 2500000].
	# Owner, 2026-12-18 (second pass): red beam 25% thinner, it swings round 40% slower,
	# both bosses 25% less health ("boss_mods", see Bosses.make).
	{"name": "Twin Terror", "map": [52, 32], "time": 130, "goal": "survive", "lives": 4,
		# Third pass (owner, 2026-12-18): the bosses send only grunts, 5 a wave, and a ring
		# of 8 curved walls (his sketch) replaces the tombstones.
		"boss_mods": {"hp": 0.75, "beam": 0.75, "turn": 0.6, "minion": "grunt", "pack": 5}, "walls": "ring",
		"hint": "The walls stop the beam, the shots and the grunts: duck behind them",
		"spawn": {}, "rate": [99.0, 99.0, 1.0],
		"events": [[1.5, 0, "boss", "watcher", 6], [40.0, 0, "boss", "warden", 6]], "rank": "boss", "stars": [0, 130, 80]},
]

static func count() -> int:
	return LEVELS.size()

## Level `id` (1-based) as a full rule set, with defaults filled in.
static func level(id: int) -> Dictionary:
	var l: Dictionary = (LEVELS[id - 1] as Dictionary).duplicate(true)
	l.id = id
	l.world = world_of(id)
	l.campaign = true
	l.title = l.name
	l = _defaults(l, (WORLDS[l.world] as Dictionary).grid)
	match rank_of(id):
		"time":
			l.goal = "survive"
			l.time = int(l.stars[0])
		"score":
			l.goal = "score"
			l.time = 0
		"boss":
			l.goal = "boss"
			l.time = 0
	return l

## Cursed (owner 2026-12-19: "the same as campaign but harder"): the same level with the
## swarm coming a quarter faster, timed events sooner, every boss a tier up (cap 8) and a
## quarter tougher, one life less (never under 1) and extra bombs / lives later. Stars by the
## same marks, counted apart. Was: the same rules, only without your familiar.
static func cursed(r: Dictionary) -> Dictionary:
	var c := r.duplicate(true)
	var rate: Array = c.rate
	if float(rate[0]) < 90.0:
		c.rate = [float(rate[0]) * 0.75, float(rate[1]) * 0.75, rate[2]]
	var evs: Array = []
	for ev in c.events:
		var e: Array = (ev as Array).duplicate()
		if str(e[2]) == "boss":
			e[4] = mini(8, int(e[4]) + 1)
		elif float(e[1]) > 0.0:
			e[1] = float(e[1]) * 0.8
		evs.append(e)
	c.events = evs
	var mods: Dictionary = (c.get("boss_mods", {}) as Dictionary).duplicate()
	mods["hp"] = float(mods.get("hp", 1.0)) * 1.25
	c.boss_mods = mods
	if int(c.lives) > 0:
		c.lives = maxi(1, int(c.lives) - 1)
	c.bomb_every = int(int(c.bomb_every) * 1.3)
	c.life_every = int(int(c.life_every) * 1.3)
	c.cursed = true
	return c

## "time", "score" or "boss": how level `id` is starred (header, "rank").
static func rank_of(id: int) -> String:
	return str((LEVELS[id - 1] as Dictionary).get("rank", "time"))

static func classic(mode: String) -> Dictionary:
	var m: Dictionary = (CLASSIC[mode] as Dictionary).duplicate(true)
	m.mode = mode
	m.campaign = false
	return _defaults(m, (WORLDS[0] as Dictionary).grid)

static func _defaults(r: Dictionary, grid: Color) -> Dictionary:
	var d := {"lives": 3, "bombs": 3, "bomb_every": 0, "life_every": 0, "time": 0, "gun": true, "king": false,
		"gates": [], "waves": [], "events": [], "ramp_speed": 1.0, "n": 0, "stars": [0, 0], "hint": "", "grid": grid}
	for k in d:
		if not r.has(k):
			r[k] = d[k]
	var m: Array = r.map
	if int(m[0]) > TINY_MAP:
		r.map = [int(round(float(m[0]) * MAP_SCALE)), int(round(float(m[1]) * MAP_SCALE))]
	return r

## 0-based world index of a level: a world ends with its boss level.
## The hub demo (owner 2026-12-24): world 1, its boss included.
static func demo_last() -> int:
	for id in range(1, LEVELS.size() + 1):
		if is_boss(id):
			return id
	return LEVELS.size()

static func world_of(id: int) -> int:
	var w := 0
	for i in range(1, id):
		if is_boss(i):
			w += 1
	return mini(w, WORLDS.size() - 1)

static func world_levels(w: int) -> Array:
	var out: Array = []
	for id in range(1, count() + 1):
		if world_of(id) == w:
			out.append(id)
	return out

## The bosses a level brings, as [[kind, tier]...] (empty: no boss).
static func bosses_of(id: int) -> Array:
	var out: Array = []
	for ev in (LEVELS[id - 1] as Dictionary).get("events", []):
		if str(ev[2]) == "boss":
			out.append([str(ev[3]), maxi(1, int(ev[4]))])
	return out

static func is_boss(id: int) -> bool:
	return not bosses_of(id).is_empty()

## The first level with a boss (beating it brings the first familiar).
static func first_boss() -> int:
	for id in range(1, count() + 1):
		if is_boss(id):
			return id
	return 0

## The classic modes a boss level's victory opens.
static func modes_opened_by(id: int) -> Array:
	var out: Array = []
	for m in MODE_ORDER:
		if int(MODE_UNLOCK[m]) == id:
			out.append(m)
	return out

## Stars for a run of level `id`: `secs` seconds flown (boss: when the last
## boss died), `won` = every boss beaten (boss levels only). 0 = not cleared.
static func stars_for(id: int, score: int, secs: float, won: bool = false) -> int:
	var st: Array = (LEVELS[id - 1] as Dictionary).stars
	match rank_of(id):
		"score":
			return (1 if score >= int(st[0]) else 0) + (1 if score >= int(st[1]) else 0) + (1 if score >= int(st[2]) else 0)
		"boss":
			if not won:
				return 0
			return 1 + (1 if secs <= float(st[1]) else 0) + (1 if secs <= float(st[2]) else 0)
	return (1 if secs >= float(st[0]) else 0) + (1 if secs >= float(st[1]) else 0) + (1 if secs >= float(st[2]) else 0)

## Where a run stands on the way to ★★★, for the progress bar: fill 0..1 and
## the ★ / ★★ marks on the same 0..1 scale (the end of the bar is ★★★).
## Boss levels: the fill is the time left for ★★★ and ★★ (it drains), marks at
## the ★★ / ★★★ times.
static func star_bar(id: int, score: int, secs: float) -> Dictionary:
	var st: Array = (LEVELS[id - 1] as Dictionary).stars
	match rank_of(id):
		"score":
			var top := float(st[2])
			return {"fill": clampf(score / top, 0.0, 1.0), "marks": [float(st[0]) / top, float(st[1]) / top]}
		"boss":
			var slow := float(st[1])
			return {"fill": clampf(1.0 - secs / slow, 0.0, 1.0), "marks": [1.0 - float(st[2]) / slow]}
	var top := float(st[2])
	return {"fill": clampf(secs / top, 0.0, 1.0), "marks": [float(st[0]) / top, float(st[1]) / top]}

## The next star, in words: "★★ at 65,000" / "★★ at 1:40" / "★★★ if beaten by 0:55" ("" = all in).
static func next_star_text(id: int, score: int, secs: float) -> String:
	var tr_ := func(s: String) -> String: return str(TranslationServer.translate(s))
	var st: Array = (LEVELS[id - 1] as Dictionary).stars
	match rank_of(id):
		"score":
			for i in 3:
				if score < int(st[i]):
					return "%s %s" % ["★".repeat(i + 1), _num(int(st[i]))]
			return ""
		"boss":
			for i in [2, 1]:
				if secs <= float(st[i]):
					return tr_.call("%s if beaten by %s") % ["★".repeat(i + 1), clock(float(st[i]))]
			return tr_.call("★ beat every boss")
	for i in 3:
		if secs < float(st[i]):
			return "%s %s" % ["★".repeat(i + 1), clock(float(st[i]))]
	return ""

## The three marks of level `id`, for its card: "★ 1:20 · ★★ 1:45 · ★★★ 2:15" and so on.
static func stars_text(id: int) -> String:
	var tr_ := func(s: String) -> String: return str(TranslationServer.translate(s))
	var st: Array = (LEVELS[id - 1] as Dictionary).stars
	match rank_of(id):
		"score":
			return "★ %s   ·   ★★ %s   ·   ★★★ %s" % [_num(int(st[0])), _num(int(st[1])), _num(int(st[2]))]
		"boss":
			return "★ %s   ·   ★★ %s   ·   ★★★ %s" % [tr_.call("Beat it"), tr_.call("by %s") % clock(float(st[1])), tr_.call("by %s") % clock(float(st[2]))]
	return "★ %s   ·   ★★ %s   ·   ★★★ %s" % [clock(float(st[0])), clock(float(st[1])), clock(float(st[2]))]

static func clock(secs: float) -> String:
	var n := int(ceil(secs))
	return "%d:%02d" % [n / 60, n % 60]

static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

## What the player has to do, in words (translated).
static func goal_text(r: Dictionary) -> String:
	var tr_ := func(s: String) -> String: return str(TranslationServer.translate(s))
	match str(r.goal):
		"survive":
			var g: String = tr_.call("Survive %d seconds") % int(r.time)
			var names: PackedStringArray = []
			for ev in r.events:
				if str(ev[2]) == "boss":
					names.append(tr_.call(boss_name(str(ev[3]))))
			if not names.is_empty():
				g += " · " + tr_.call("%s is here") % " + ".join(names)
			return g
		"kills":
			return tr_.call("Destroy %d enemies") % int(r.n)
		"score":
			return tr_.call("Score points: no clock")
		"boss":
			if r.get("campaign", false):
				var names: PackedStringArray = []
				for ev in r.events:
					if str(ev[2]) == "boss":
						names.append(tr_.call(boss_name(str(ev[3]))))
				return tr_.call("Defeat %s") % " + ".join(names)
			return tr_.call("Defeat every boss")
	return tr_.call("Score as much as you can")

static func boss_name(kind: String) -> String:
	return {"queen": "Hive Queen", "serpent": "Serpent King", "scorpion": "Bone Scorpion", "lord": "Gravity Lord",
		"titan": "Titan", "watcher": "Watcher", "warden": "Warden"}.get(kind, "Boss")

## Rule notes shown on a level's card ("No gun", "1 life"...), translated.
static func rule_notes(r: Dictionary) -> String:
	var tr_ := func(s: String) -> String: return str(TranslationServer.translate(s))
	var notes: PackedStringArray = []
	if not r.gun:
		notes.append(tr_.call("No pins: fly through seals to blow enemies up"))
	if r.king:
		notes.append(tr_.call("You can only shoot inside a sacred circle"))
	if not (r.waves as Array).is_empty():
		notes.append(tr_.call("Walls of darts"))
	if int(r.lives) == 1:
		notes.append(tr_.call("1 life"))
	elif int(r.lives) > 1:
		notes.append(tr_.call("%d lives") % int(r.lives))
	if int(r.bombs) == 0:
		notes.append(tr_.call("No bombs"))
	return " · ".join(notes)

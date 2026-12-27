extends RefCounted

## Throttle: the courses. None of them is a road: each is a dirt trail through real country (forest, canyon, jungle,
## snow, volcano, a floodlit arena), written as a few points [x, z, height] in metres. build() turns them into one
## sample a metre (STEP), then lays the FEATURES on it (ramps, tables, doubles, whoops, drop-offs, rock gardens,
## streams, lava gaps), the banked turns (berms) and what the ground is made of.
##
## Everything a wheel touches comes from ground(): centre line + feature + berm. The engine rides on it and the world
## (throttle_land.gd) draws it, so what you see is what you ride.
##
## A feature is written [where (0..1 of the lap), kind, size]; build() moves it to the straightest free spot near there,
## so a jump never ends up in the middle of a bend.

const STEP := 1.0
const SCALE := 1.3            # the points below are drawn small; the trail is this much bigger (heights are as written)
const SHOULDER := 4.6          # rough ground beside the trail, still rideable (slow)

## What the ground is made of. grip = how the bike turns, top = share of top speed, drag = how quickly it is pulled down
## to that, dust = colour of what the wheels throw.
enum {DIRT, GRAVEL, MUD, SAND, WATER, GRASS, SNOW, ICE, ROCK, ASH, LAVA}
const SURF := [
	{"id": "dirt", "name": "Dirt", "grip": 1.0, "top": 1.0, "drag": 1.0},
	{"id": "gravel", "name": "Gravel", "grip": 0.84, "top": 0.97, "drag": 1.0},
	{"id": "mud", "name": "Mud", "grip": 0.66, "top": 0.68, "drag": 1.6},
	{"id": "sand", "name": "Deep sand", "grip": 0.74, "top": 0.8, "drag": 1.3},
	{"id": "water", "name": "Water", "grip": 0.8, "top": 0.6, "drag": 2.4},
	{"id": "grass", "name": "Grass", "grip": 0.8, "top": 0.72, "drag": 1.2},
	{"id": "snow", "name": "Snow", "grip": 0.8, "top": 0.95, "drag": 1.0},
	{"id": "ice", "name": "Ice", "grip": 0.42, "top": 1.0, "drag": 0.4},
	{"id": "rock", "name": "Rock", "grip": 0.95, "top": 0.93, "drag": 1.0},
	{"id": "ash", "name": "Ash", "grip": 0.8, "top": 0.94, "drag": 1.0},
	{"id": "lava", "name": "Lava", "grip": 0.8, "top": 0.5, "drag": 3.0},
]

## theme -> what the trail is made of, and what lies beside it
const BASE := {"forest": [DIRT, GRASS], "desert": [DIRT, SAND], "jungle": [DIRT, GRASS], "snow": [SNOW, SNOW], "volcano": [ASH, ROCK], "arena": [DIRT, DIRT]}

## patches: [where, metres long, surface, from, to] (from / to across the trail, -1 = left edge, 1 = right edge)
const TRACKS := [
	{"id": "pinewood", "name": "Pinewood Loop", "theme": "forest", "width": 11.0, "laps": 3,
		"pts": [[0,0,6],[60,-6,6],[120,4,9],[170,40,14],[178,95,18],[140,130,20],[90,118,22],[55,140,24],[50,190,20],[90,225,16],[80,275,12],[30,290,10],[-30,268,10],[-50,215,12],[-20,170,16],[-10,120,16],[-50,90,12],[-62,40,8],[-40,8,6]],
		"feats": [[0.08, "roll", 1.6], [0.15, "table", 1.9], [0.36, "whoops", 4], [0.5, "stream", 1.0], [0.6, "table", 2.1], [0.74, "roll", 1.8], [0.86, "table", 1.8]],
		"patches": [[0.27, 26, MUD, -1.0, 0.1], [0.68, 40, GRAVEL, -1.0, 1.0]]},
	{"id": "creekside", "name": "Creekside", "theme": "forest", "width": 10.5, "laps": 3,
		"pts": [[0,0,8],[55,14,8],[100,-14,9],[150,-20,8],[190,14,10],[180,62,13],[130,72,11],[96,100,8],[110,146,10],[160,164,14],[170,212,18],[125,240,16],[74,218,12],[34,184,9],[-14,196,10],[-62,180,12],[-72,132,13],[-30,106,11],[-14,70,8],[-52,48,9],[-98,40,10],[-104,-4,10],[-52,-14,9]],
		"feats": [[0.09, "stream", 1.0], [0.21, "double", 1.7], [0.31, "stream", 1.2], [0.43, "table", 2.2], [0.57, "stream", 1.0], [0.66, "log", 0.5], [0.71, "roll", 1.7], [0.83, "stream", 1.1], [0.93, "whoops", 4]],
		"patches": [[0.26, 30, MUD, -0.2, 1.0], [0.52, 26, MUD, -1.0, 0.2], [0.76, 30, GRAVEL, -1.0, 1.0]]},
	{"id": "timberline", "name": "Timberline", "theme": "forest", "width": 10.5, "laps": 3,
		"pts": [[0,0,4],[70,0,6],[140,10,13],[190,45,21],[180,92,28],[125,98,34],[70,90,40],[30,118,46],[52,158,51],[110,160,56],[170,165,60],[205,205,63],[180,252,63],[120,255,58],[60,240,51],[0,250,43],[-50,225,35],[-60,170,27],[-40,115,20],[-70,65,13],[-60,15,7]],
		"feats": [[0.07, "table", 1.8], [0.24, "roll", 1.6], [0.29, "rocks", 0.24], [0.43, "whoops", 4], [0.58, "drop", 3.4], [0.67, "mega", 3.0], [0.76, "drop", 3.2], [0.85, "table", 2.2], [0.94, "stream", 1.0]],
		"patches": [[0.17, 34, GRAVEL, -1.0, 1.0], [0.36, 30, ROCK, -1.0, 1.0], [0.5, 24, MUD, -1.0, 0.0]]},
	{"id": "dunes", "name": "Dune Sea", "theme": "desert", "width": 12.5, "laps": 3,
		"pts": [[0,0,4],[62,16,9],[122,-6,5],[186,12,11],[238,-16,6],[288,18,10],[276,70,5],[218,82,11],[168,60,6],[118,84,12],[128,136,6],[84,172,10],[28,150,5],[-24,170,11],[-76,140,5],[-72,86,9],[-104,40,5],[-58,2,8]],
		"feats": [[0.07, "roll", 2.2], [0.14, "roll", 2.4], [0.21, "table", 2.2], [0.35, "whoops", 6], [0.45, "roll", 2.6], [0.61, "roll", 2.4], [0.68, "table", 2.2], [0.8, "whoops", 5], [0.92, "roll", 2.0]],
		"patches": [[0.11, 34, SAND, -1.0, 0.0], [0.28, 34, SAND, 0.0, 1.0], [0.52, 40, SAND, -1.0, 0.1], [0.74, 34, SAND, -0.1, 1.0]]},
	{"id": "redrock", "name": "Red Rock Canyon", "theme": "desert", "width": 11.5, "laps": 3,
		"pts": [[0,0,5],[80,0,6],[160,-10,10],[230,10,18],[250,64,24],[205,96,28],[150,84,30],[100,106,32],[104,156,30],[160,176,26],[222,190,22],[236,240,18],[190,275,16],[120,262,16],[60,280,14],[0,262,12],[-20,210,10],[20,165,10],[24,115,10],[-24,86,9],[-72,60,7],[-62,14,5]],
		"feats": [[0.06, "table", 2.0], [0.13, "mega", 3.0], [0.27, "rocks", 0.24], [0.41, "drop", 3.6], [0.49, "table", 2.2], [0.6, "double", 1.8], [0.68, "whoops", 5], [0.8, "stream", 1.0], [0.88, "table", 2.0]],
		"patches": [[0.2, 34, ROCK, -1.0, 1.0], [0.34, 28, SAND, -1.0, 0.1], [0.55, 32, SAND, -0.1, 1.0], [0.75, 30, GRAVEL, -1.0, 1.0]]},
	{"id": "oldmine", "name": "Old Mine Pit", "theme": "desert", "width": 10.5, "laps": 3,
		"pts": [[0,0,38],[64,-10,37],[130,6,33],[186,42,28],[228,90,22],[212,142,16],[156,150,10],[112,116,6],[66,88,4],[20,104,6],[22,152,11],[66,182,16],[74,232,21],[28,262,26],[-28,248,31],[-52,198,35],[-46,142,38],[-62,88,40],[-44,30,40]],
		"feats": [[0.07, "roll", 1.6], [0.14, "drop", 3.6], [0.22, "mega", 3.0], [0.38, "table", 2.2], [0.45, "log", 0.5], [0.55, "rocks", 0.26], [0.66, "whoops", 4], [0.8, "double", 1.8], [0.9, "table", 2.0]],
		"patches": [[0.3, 36, GRAVEL, -1.0, 1.0], [0.42, 26, MUD, -1.0, 0.2], [0.6, 34, GRAVEL, -1.0, 1.0], [0.75, 26, SAND, 0.0, 1.0]]},
	{"id": "monsoon", "name": "Monsoon Mudway", "theme": "jungle", "width": 11.0, "laps": 3,
		"pts": [[0,0,6],[52,14,6],[98,-16,8],[148,-8,11],[164,40,14],[126,76,12],[122,122,9],[168,146,8],[180,196,10],[136,230,12],[86,214,10],[62,170,7],[18,152,6],[-26,180,8],[-24,232,10],[-70,262,11],[-116,236,12],[-112,186,11],[-82,146,9],[-106,104,8],[-92,56,7],[-46,40,6],[-36,8,6]],
		"feats": [[0.1, "table", 1.9], [0.24, "stream", 1.1], [0.35, "roll", 1.7], [0.44, "double", 1.6], [0.53, "stream", 1.1], [0.62, "whoops", 4], [0.75, "table", 2.0], [0.86, "log", 0.5]],
		"patches": [[0.06, 24, MUD, -1.0, 0.0], [0.17, 36, MUD, -0.3, 1.0], [0.29, 30, MUD, -1.0, 0.2], [0.4, 30, MUD, -0.1, 1.0], [0.58, 34, MUD, -1.0, 1.0], [0.7, 30, MUD, -1.0, 0.1], [0.82, 30, MUD, 0.0, 1.0]]},
	{"id": "riverrun", "name": "River Run", "theme": "jungle", "width": 11.0, "laps": 3,
		"pts": [[0,0,18],[66,-10,16],[128,14,13],[192,-6,11],[256,12,9],[318,-8,7],[366,16,6],[372,64,8],[326,88,12],[268,72,15],[214,94,19],[158,74,22],[100,98,25],[42,78,27],[-14,96,26],[-60,68,23],[-50,18,20]],
		"feats": [[0.07, "stream", 1.2], [0.14, "table", 2.0], [0.2, "stream", 1.2], [0.27, "double", 1.7], [0.33, "stream", 1.3], [0.5, "roll", 1.8], [0.57, "stream", 1.1], [0.65, "table", 2.2], [0.74, "whoops", 4], [0.85, "drop", 3.0]],
		"patches": [[0.4, 30, MUD, -1.0, 0.2], [0.61, 30, MUD, -0.2, 1.0], [0.8, 30, GRAVEL, -1.0, 1.0]]},
	{"id": "fernfalls", "name": "Fern Falls", "theme": "jungle", "width": 10.5, "laps": 3,
		"pts": [[0,-112,33],[86,-98,29],[122,-27,25],[127,50,21],[59,99,17],[-24,122,13],[-93,75,9],[-128,20,6],[-112,-34,4],[-66,-34,5],[-58,10,8],[-42,48,12],[2,58,16],[54,47,20],[65,0,24],[54,-47,28],[2,-58,32],[-42,-84,33]],
		"feats": [[0.08, "drop", 3.4], [0.17, "table", 2.2], [0.26, "stream", 1.1], [0.34, "mega", 3.0], [0.44, "drop", 3.2], [0.53, "stream", 1.2], [0.67, "roll", 1.7], [0.74, "whoops", 4], [0.83, "log", 0.5], [0.92, "table", 1.9]],
		"patches": [[0.13, 30, MUD, -1.0, 0.0], [0.39, 32, MUD, -0.1, 1.0], [0.6, 30, MUD, -1.0, 0.3], [0.79, 28, ROCK, -1.0, 1.0]]},
	{"id": "glacier", "name": "Glacier Lake", "theme": "snow", "width": 12.0, "laps": 3,
		"pts": [[0,0,10],[70,-26,10],[150,-30,11],[222,-4,13],[262,54,16],[258,124,19],[206,164,18],[158,136,15],[118,96,12],[66,104,10],[52,152,10],[90,196,12],[84,246,14],[26,262,14],[-26,230,13],[-44,174,12],[-34,112,11],[-54,54,10]],
		"feats": [[0.07, "table", 2.0], [0.16, "roll", 2.0], [0.25, "mega", 3.0], [0.37, "stream", 1.0], [0.44, "table", 2.2], [0.57, "whoops", 5], [0.7, "roll", 2.0], [0.77, "double", 1.8], [0.9, "table", 2.0]],
		"patches": [[0.12, 40, ICE, -1.0, 0.1], [0.32, 40, ICE, 0.0, 1.0], [0.5, 56, ICE, -1.0, 1.0], [0.83, 40, ICE, -1.0, 0.2]]},
	{"id": "whiteout", "name": "Whiteout Ridge", "theme": "snow", "width": 11.0, "laps": 3,
		"pts": [[0,0,12],[58,-20,17],[120,-10,25],[150,42,33],[116,86,39],[122,138,45],[172,164,50],[230,150,53],[272,184,50],[262,238,43],[208,256,37],[152,240,32],[96,252,27],[42,232,22],[34,180,18],[-4,142,16],[-54,124,14],[-68,72,13],[-46,22,12]],
		"feats": [[0.08, "roll", 1.7], [0.22, "table", 1.9], [0.38, "whoops", 4], [0.47, "table", 2.2], [0.55, "drop", 3.6], [0.63, "table", 2.3], [0.71, "drop", 3.4], [0.81, "double", 1.8], [0.9, "stream", 1.0]],
		"patches": [[0.16, 34, ROCK, -1.0, 1.0], [0.32, 34, ICE, -1.0, 0.0], [0.6, 30, ICE, 0.1, 1.0], [0.86, 34, ICE, -1.0, 0.1]]},
	{"id": "frostpeak", "name": "Frostpeak Descent", "theme": "snow", "width": 10.5, "laps": 3,
		"pts": [[0,0,72],[60,-8,69],[124,4,63],[168,40,57],[140,82,52],[84,74,48],[28,86,43],[8,126,38],[52,152,34],[112,142,29],[164,160,24],[176,206,19],[128,234,16],[70,222,13],[14,238,11],[-46,226,14],[-86,184,22],[-78,130,33],[-100,78,46],[-72,24,62]],
		"feats": [[0.07, "drop", 3.4], [0.14, "table", 2.0], [0.24, "mega", 3.2], [0.31, "roll", 1.8], [0.41, "drop", 3.6], [0.48, "whoops", 4], [0.59, "stream", 1.0], [0.65, "double", 1.8], [0.8, "roll", 1.6], [0.91, "table", 1.8]],
		"patches": [[0.2, 30, ICE, -1.0, 0.0], [0.36, 30, ICE, 0.0, 1.0], [0.54, 34, ICE, -1.0, 0.2], [0.86, 40, ROCK, -1.0, 1.0]]},
	{"id": "blackcone", "name": "Black Cone", "theme": "volcano", "width": 11.0, "laps": 3,
		"pts": [[0,0,14],[72,-14,17],[142,-2,23],[200,40,31],[222,106,40],[202,172,46],[146,208,44],[84,204,40],[52,160,44],[86,122,50],[74,78,48],[22,72,40],[-20,108,33],[-26,164,27],[-66,196,21],[-112,172,17],[-124,116,15],[-104,58,14],[-56,18,13]],
		"feats": [[0.07, "table", 2.0], [0.15, "lava", 1.6], [0.25, "rocks", 0.24], [0.33, "roll", 1.8], [0.45, "table", 2.2], [0.6, "drop", 3.6], [0.69, "lava", 1.6], [0.77, "whoops", 5], [0.87, "mega", 3.0]],
		"patches": [[0.2, 30, GRAVEL, -1.0, 1.0], [0.39, 30, ROCK, -1.0, 1.0], [0.55, 26, ROCK, -1.0, 1.0], [0.82, 34, GRAVEL, -1.0, 1.0]]},
	{"id": "emberline", "name": "Emberline", "theme": "volcano", "width": 11.0, "laps": 3,
		"pts": [[0,0,30],[50,34,26],[104,52,21],[160,40,17],[214,58,13],[232,108,10],[188,142,8],[142,168,7],[128,220,8],[96,266,11],[42,262,16],[24,212,21],[-8,172,26],[-60,154,31],[-106,120,35],[-92,68,38],[-60,20,36]],
		"feats": [[0.08, "drop", 3.4], [0.16, "lava", 1.6], [0.24, "table", 2.2], [0.37, "lava", 1.7], [0.46, "whoops", 5], [0.6, "rocks", 0.26], [0.67, "lava", 1.6], [0.76, "roll", 1.8], [0.9, "table", 2.0]],
		"patches": [[0.31, 30, ROCK, -1.0, 1.0], [0.42, 30, GRAVEL, -1.0, 1.0], [0.55, 34, ROCK, -1.0, 1.0], [0.82, 34, GRAVEL, -1.0, 1.0]]},
	{"id": "arena", "name": "Midnight Arena", "theme": "arena", "width": 10.5, "laps": 4,
		"pts": [[0,0,2],[40,0,2],[80,2,2],[110,20,2],[108,52,2],[78,62,2],[34,60,2],[-6,62,2],[-34,82,2],[-18,110,2],[24,112,2],[72,108,2],[110,122,2],[108,156,2],[70,166,2],[14,164,2],[-46,164,2],[-88,148,2],[-94,104,2],[-84,54,2],[-62,14,2],[-30,0,2]],
		"feats": [[0.07, "table", 2.0], [0.22, "whoops", 6], [0.28, "double", 1.9], [0.41, "table", 2.2], [0.46, "double", 1.9], [0.6, "mega", 3.2], [0.67, "whoops", 7], [0.82, "table", 2.2], [0.9, "roll", 1.8]],
		"patches": [[0.35, 22, SAND, -1.0, 1.0], [0.77, 22, MUD, -1.0, 0.1]]},
	{"id": "school", "name": "Training Ground", "theme": "forest", "width": 12.0, "laps": 2, "school": true,
		"pts": [[0,0,3],[60,-3,3],[120,2,3],[160,30,3.5],[152,74,4],[104,94,4],[40,90,3.5],[-30,94,3],[-86,84,3],[-106,46,3],[-84,8,3],[-40,0,3]],
		"feats": [[0.14, "table", 1.8], [0.46, "roll", 1.6], [0.58, "mega", 2.6], [0.92, "whoops", 3]],
		"patches": [[0.36, 22, MUD, -1.0, 0.0], [0.74, 22, SAND, 0.0, 1.0]]},
]

## "top" / "skill" = how the rivals ride there. Reversed bends ("mirror") and extra laps keep a course fresh in a later cup.
const CUPS := [
	{"id": "backwoods", "name": "Backwoods Cup", "tracks": [0, 1, 2], "class": 0, "top": 22.5, "skill": 0.86},
	{"id": "canyon", "name": "Canyon Cup", "tracks": [3, 4, 5], "class": 0, "top": 23.5, "skill": 0.9},
	{"id": "monsoon", "name": "Monsoon Cup", "tracks": [6, 7, 8], "class": 1, "top": 25.0, "skill": 0.93},
	{"id": "summit", "name": "Summit Cup", "tracks": [9, 10, 11], "class": 1, "top": 26.5, "skill": 0.96},
	{"id": "inferno", "name": "Inferno Cup", "tracks": [12, 14, 13], "class": 2, "top": 28.0, "skill": 0.98},
	{"id": "masters", "name": "Throttle Masters", "tracks": [2, 5, 8, 11, 14], "class": 2, "top": 29.5, "skill": 1.0, "mirror": true},
]
const SCHOOL := 15

static func count() -> int:
	return TRACKS.size()

## How many can be raced (the training ground is only for practice).
static func races() -> int:
	return TRACKS.size() - 1

## Practice: a lap this quick (seconds, Normal speed) is worth gold; silver and bronze leave a little more time.
## Measured with the computer's best rider, alone (tools/test_throttle.gd -- --tracks=a-b --laps): its best lap plus 2%.
const GOLD := {"pinewood": 52.6, "creekside": 62.0, "timberline": 63.5, "dunes": 56.2, "redrock": 70.2, "oldmine": 57.0, "monsoon": 62.8, "riverrun": 54.7, "fernfalls": 59.4, "glacier": 63.8, "whiteout": 59.9, "frostpeak": 64.9, "blackcone": 64.0, "emberline": 53.2, "arena": 48.0, "school": 32.6}
const MEDAL_SPAN := [1.0, 1.07, 1.18]

static func medal_time(ti: int, medal: int) -> float:
	return float(GOLD.get(str(TRACKS[ti].id), 60.0)) * float(MEDAL_SPAN[clampi(medal - 1, 0, 2)])

## 1 gold, 2 silver, 3 bronze, 0 none.
static func medal_of(ti: int, secs: float) -> int:
	for m in 3:
		if secs <= medal_time(ti, m + 1):
			return m + 1
	return 0

static func race_of(cup: int, race: int) -> Dictionary:
	var c: Dictionary = CUPS[cup]
	var ti := int(c.tracks[race])
	return {"track": ti, "mirror": bool(c.get("mirror", false)), "laps": int(TRACKS[ti].laps)}

# ---------- features ----------

## Metres a feature takes, and its height at `s` metres into it (n = whoops: how many).
static func feat_len(kind: String, size: float) -> float:
	match kind:
		"roll": return 20.0
		"table": return 40.0
		"mega": return 52.0
		"double": return 34.0
		"whoops": return 8.0 * size
		"drop": return 44.0
		"rocks": return 30.0
		"log": return 4.0
		"stream": return 34.0
		"lava": return 32.0
	return 0.0

static func _ramp(t: float) -> float:       # gentle at the foot, steep at the lip
	t = clampf(t, 0.0, 1.0)
	return 0.4 * t + 0.6 * t * t

static func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 0.5 - 0.5 * cos(PI * t)

## How deep a stream is where the bikes cross it: over the axles, under the engine (metres).
const FORD := 0.36

static func feat_h(kind: String, size: float, s: float) -> float:
	match kind:
		"roll":
			return size * (0.5 - 0.5 * cos(TAU * s / 20.0))
		"table":
			return size * (_ramp(s / 9.0) if s < 9.0 else (1.0 if s < 23.0 else 1.0 - _ease((s - 23.0) / 17.0)))
		"mega":
			return size * (_ramp(s / 13.0) if s < 13.0 else (1.0 if s < 31.0 else 1.0 - _ease((s - 31.0) / 21.0)))
		"double":
			if s < 8.0:
				return size * _ramp(s / 8.0)
			if s < 10.0:
				return size * lerpf(1.0, 0.12, (s - 8.0) / 2.0)
			if s < 17.0:
				return size * 0.12
			if s < 20.0:
				return size * lerpf(0.12, 0.95, _ease((s - 17.0) / 3.0))
			return size * 0.95 * (1.0 - _ease((s - 20.0) / 14.0))
		"whoops":
			return 0.72 * (0.5 - 0.5 * cos(TAU * s / 8.0))
		"drop":
			if s < 22.0:
				return size * _ease(s / 22.0)
			if s < 25.0:
				return size * lerpf(1.0, 0.42, (s - 22.0) / 3.0)
			return size * 0.42 * (1.0 - _ease((s - 25.0) / 19.0))
		"rocks":
			var fade := clampf(minf(s, 30.0 - s) / 4.0, 0.0, 1.0)
			return size * fade * (0.5 + 0.5 * sin(s * 2.1) * sin(s * 0.83 + 1.7))
		"log":
			return size * sin(PI * clampf(s / 4.0, 0.0, 1.0))
		"stream":
			if s < 6.0:
				return -1.15 * size * _ease(s / 6.0)
			if s < 24.0:
				return -1.15 * size
			return -1.15 * size * (1.0 - _ease((s - 24.0) / 10.0))
		"lava":
			if s < 9.0:
				return size * _ramp(s / 9.0)
			if s < 11.0:
				return lerpf(size, -1.6, (s - 9.0) / 2.0)
			if s < 16.0:
				return -1.6
			if s < 18.0:
				return lerpf(-1.6, size * 0.5, (s - 16.0) / 2.0)
			return size * 0.5 * (1.0 - _ease((s - 18.0) / 14.0))
	return 0.0

## Under water (or lava) at `s` metres into a stream / lava gap?
static func feat_wet(kind: String, s: float) -> bool:
	return (kind == "stream" and s > 3.7 and s < 27.8) or (kind == "lava" and s > 9.8 and s < 17.2)

# ---------- building ----------

static func _cr(a: float, b: float, c: float, d: float, t: float) -> float:
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)

static func build(index: int, mirror: bool = false) -> Dictionary:
	var src: Dictionary = TRACKS[index]
	var p: Array = src.pts
	var np := p.size()
	var flip := -1.0 if mirror else 1.0
	# the curve, fine; then one sample a metre
	var fine: Array[Vector3] = []
	for i in np:
		var q0: Array = p[(i - 1 + np) % np]
		var q1: Array = p[i]
		var q2: Array = p[(i + 1) % np]
		var q3: Array = p[(i + 2) % np]
		for k in 40:
			var t := k / 40.0
			fine.append(Vector3(_cr(q0[0], q1[0], q2[0], q3[0], t) * SCALE, _cr(q0[2], q1[2], q2[2], q3[2], t), _cr(q0[1], q1[1], q2[1], q3[1], t) * SCALE * flip))
	var length := 0.0
	for i in fine.size():
		length += Vector2(fine[i].x, fine[i].z).distance_to(Vector2(fine[(i + 1) % fine.size()].x, fine[(i + 1) % fine.size()].z))
	var n := int(round(length / STEP))
	var gap := length / n
	var pos := PackedVector3Array()
	var i0 := 0
	var walked := 0.0
	var seg := Vector2(fine[0].x, fine[0].z).distance_to(Vector2(fine[1].x, fine[1].z))
	for s in n:
		var want := s * gap
		while walked + seg < want and i0 < fine.size() - 1:
			walked += seg
			i0 += 1
			var b := fine[(i0 + 1) % fine.size()]
			seg = Vector2(fine[i0].x, fine[i0].z).distance_to(Vector2(b.x, b.z))
		pos.append(fine[i0].lerp(fine[(i0 + 1) % fine.size()], clampf((want - walked) / maxf(seg, 0.001), 0.0, 1.0)))
	for pass_i in 6:
		pos = _smooth(pos, 3, pass_i < 4)
	for pass_i in 3:
		pos = _smooth(pos, 7, true, false)
	var dir := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var a := pos[(i - 2 + n) % n]
		var b := pos[(i + 2) % n]
		var d := Vector2(b.x - a.x, b.z - a.z).normalized()
		dir.append(d)
		right.append(Vector2(-d.y, d.x))
	var curv := PackedFloat32Array()        # + bends right
	for i in n:
		curv.append(dir[(i - 3 + n) % n].angle_to(dir[(i + 3) % n]) / (6.0 * gap))
	var half: float = float(src.width) / 2.0
	var base := PackedFloat32Array()        # the trail without its features
	for v in pos:
		base.append(v.y)
	# ---- features: each on the straightest free stretch near where it was asked for
	var lift := PackedFloat32Array()
	lift.resize(n)
	var taken := PackedByteArray()
	taken.resize(n)
	for i in range(-48, 40):
		taken[posmod(i, n)] = 1
	var feats: Array = []
	for f in src.feats:
		var kind := str(f[1])
		var size := float(f[2])
		var len_m := feat_len(kind, size)
		var room := int(ceil(len_m / gap))
		var flies: bool = kind not in ["roll", "rocks", "log", "stream", "whoops"]
		var after := 14 if flies else 0                         # a landing needs room before a bend
		var best := -1
		var best_bad := INF
		for off in range(-90, 91, 3):
			var s0 := posmod(int(float(f[0]) * n) + off, n)
			var free := true
			var bend := 0.0
			for k in range(-6, room + after + 4):
				var j := posmod(s0 + k, n)
				if taken[j] == 1:
					free = false
					break
				bend += absf(curv[j]) * gap
			if not free:
				continue
			var bad := bend * (1.0 if flies else 0.6) + absf(off) * 0.0012
			if bad < best_bad:
				best_bad = bad
				best = s0
		if best < 0:
			continue
		for k in range(-6, room + mini(after, 8) + 4):
			taken[posmod(best + k, n)] = 1
		for k in range(room + 1):
			lift[posmod(best + k, n)] = feat_h(kind, size, minf(k * gap, len_m))
		feats.append({"kind": kind, "size": size, "i": best, "n": room, "bend": absf((dir[(best + room / 4) % n] as Vector2).angle_to(dir[(best + room) % n]))})
	feats.sort_custom(func(a, b): return a.i < b.i)
	# streams lie level: the trail beside them is eased onto one height first
	for f in feats:
		if f.kind in ["stream", "lava"]:
			var level: float = base[posmod(int(f.i) + int(f.n) / 2, n)]
			for k in range(-18, int(f.n) + 19):
				var w := smoothstep(-18.0, 0.0, k) * (1.0 - smoothstep(float(f.n), float(f.n) + 18.0, k))
				var j := posmod(int(f.i) + k, n)
				base[j] = lerpf(base[j], level, w)
	var wet := PackedByteArray()
	wet.resize(n)
	var open := PackedByteArray()
	open.resize(n)
	for f in feats:
		if f.kind in ["stream", "lava"]:
			var mid: float = (16.0 if f.kind == "stream" else 13.5) / gap
			var level := base[posmod(int(f.i + mid), n)] - (1.15 * float(f.size) - FORD if f.kind == "stream" else 0.7)
			f["mid"] = posmod(int(f.i + mid), n)
			f["level"] = level
			for k in range(int(f.n) + 1):
				open[posmod(int(f.i) + k, n)] = 1
				if feat_wet(str(f.kind), k * gap):
					wet[posmod(int(f.i) + k, n)] = 1 if f.kind == "stream" else 2
	for i in n:
		pos[i].y = base[i] + lift[i]
	# ---- berms: the outside of a bend is banked up
	var berm := PackedFloat32Array()         # + = the right side is up (a left-hand bend), metres
	for i in n:
		var c := curv[i]
		berm.append(-signf(c) * clampf((absf(c) - 1.0 / 62.0) * 62.0, 0.0, 1.0) * 1.35 if not src.get("flat", false) else 0.0)
	for pass_i in 5:
		var out := berm.duplicate()
		for i in n:
			out[i] = (berm[(i - 3 + n) % n] + berm[i] * 2.0 + berm[(i + 3) % n]) / 4.0
		berm = out
	for i in n:                              # none on a jump or in the water
		if absf(lift[i]) > 0.02:
			berm[i] *= 0.35
	# ---- what the ground is made of
	var kind_of := PackedByteArray()
	var from := PackedFloat32Array()
	var to := PackedFloat32Array()
	kind_of.resize(n)
	from.resize(n)
	to.resize(n)
	kind_of.fill(255)
	for pt in src.patches:
		var s0 := int(float(pt[0]) * n)
		for k in int(pt[1]):
			var j := posmod(s0 + k, n)
			# rounded ends
			var u := clampf(minf(k, int(pt[1]) - k) / 6.0, 0.0, 1.0)
			var mid := (float(pt[3]) + float(pt[4])) / 2.0
			kind_of[j] = int(pt[2])
			from[j] = lerpf(mid, float(pt[3]), sqrt(u)) * half - (0.6 if float(pt[3]) <= -1.0 else 0.0)
			to[j] = lerpf(mid, float(pt[4]), sqrt(u)) * half + (0.6 if float(pt[4]) >= 1.0 else 0.0)
			if mirror:
				var x := from[j]
				from[j] = -to[j]
				to[j] = -x
	# ---- checkpoints at the quarters, never on a feature
	var checks: Array = []
	for q in [0.25, 0.5, 0.75]:
		var j := int(q * n)
		while lift[j % n] != 0.0 or lift[(j + 3) % n] != 0.0 or wet[j % n] != 0:
			j += 1
		checks.append(j % n)
	return {"index": index, "id": src.id, "name": src.name, "theme": src.theme, "mirror": mirror, "width": float(src.width), "half": half, "limit": half + SHOULDER,
		"laps": int(src.laps), "n": n, "step": gap, "length": length, "pos": pos, "base": base, "lift": lift, "dir": dir, "right": right, "curv": curv, "berm": berm,
		"feats": feats, "wet": wet, "open": open, "kind": kind_of, "from": from, "to": to, "checks": checks, "main": int(BASE[src.theme][0]), "side": int(BASE[src.theme][1]), "school": bool(src.get("school", false))}

static func _smooth(p: PackedVector3Array, r: int, with_y: bool, with_xz: bool = true) -> PackedVector3Array:
	var n := p.size()
	var out := p.duplicate()
	for i in n:
		var v := (p[(i - r + n) % n] + p[i] * 2.0 + p[(i + r) % n]) / 4.0
		if not with_y:
			v.y = p[i].y
		if not with_xz:
			v.x = p[i].x
			v.z = p[i].z
		out[i] = v
	return out

# ---------- what the wheels ask ----------

## How much of a feature is left `d` metres from the middle: whole on the trail, gone at the edge of the rough.
## (A stream or a lava gap crosses the whole ground, edge to edge.)
static func spread(tr: Dictionary, d: float, i: int = 0) -> float:
	if tr.open[i] == 1:
		return 1.0
	var over := absf(d) - float(tr.half) - 0.4
	return 1.0 if over <= 0.0 else 1.0 - smoothstep(0.0, SHOULDER - 0.6, over)

## Height of the ground at sample s (a fraction is fine), d metres right of the middle.
static func ground(tr: Dictionary, s: float, d: float) -> float:
	var n: int = tr.n
	var i := int(floor(s))
	var u := s - i
	i = posmod(i, n)
	var j := i + 1 if i + 1 < n else 0
	var y := lerpf(tr.base[i], tr.base[j], u) + lerpf(tr.lift[i], tr.lift[j], u) * spread(tr, d, i)
	var b := lerpf(tr.berm[i], tr.berm[j], u)
	if b != 0.0:
		var side := d * signf(b)
		if side > 0.0:
			var t := clampf(side / (float(tr.half) + 0.6), 0.0, 1.35)
			y += absf(b) * t * t * (1.0 if t <= 1.0 else maxf(0.0, 1.0 - (t - 1.0) * 1.6))
	return y

## A point on (or `lift` metres over) the ground there.
static func at(tr: Dictionary, s: float, d: float) -> Vector3:
	var n: int = tr.n
	var i := int(floor(s))
	var u := s - i
	i = posmod(i, n)
	var j := i + 1 if i + 1 < n else 0
	var p: Vector3 = (tr.pos[i] as Vector3).lerp(tr.pos[j], u)
	var r: Vector2 = (tr.right[i] as Vector2).lerp(tr.right[j], u)
	return Vector3(p.x + r.x * d, ground(tr, s, d), p.z + r.y * d)

static func surface(tr: Dictionary, i: int, d: float) -> int:
	if tr.wet[i] != 0 and absf(d) < float(tr.limit):
		return WATER if tr.wet[i] == 1 else LAVA
	if absf(d) > float(tr.half) + 0.6:
		return tr.side
	if tr.kind[i] != 255 and d >= tr.from[i] and d <= tr.to[i]:
		return tr.kind[i]
	return tr.main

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
##
## Two sorts of course:
##  - a LAP ("pts": points round a ring, [x, z, height]);
##  - ONE WAY ("path": from A to B, pieces of [metres, degrees it bends (+ = right), metres it climbs], starting at height
##    "high"; drafted with tools/throttle_routes.py). It is kept as a ring too, so everything that counts samples works the
##    same: [0 = the gate ... "fin" = the finish, then RUN_OUT metres to stop in, then RUN_UP metres behind the gate]. Between
##    the end of the run-out and the start of the run-up is a seam nobody rides over.
## The trail is not equally wide everywhere: "hw" (half its width) and "lim" (half the rideable ground) are kept per sample.

const STEP := 1.0
const SCALE := 1.3            # the points below are drawn small; the trail is this much bigger (heights are as written)
const SHOULDER := 3.4          # rough ground beside the trail, still rideable (slow); less on a "tight" one
const TIGHT_SHOULDER := 2.1
const RUN_UP := 64
const RUN_OUT := 78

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
const BASE := {"forest": [DIRT, GRASS], "desert": [DIRT, SAND], "jungle": [DIRT, GRASS], "snow": [SNOW, SNOW], "volcano": [ASH, ROCK], "arena": [DIRT, DIRT], "wild": [DIRT, GRASS]}

## patches: [where, metres long, surface, from, to] (from / to across the trail, -1 = left edge, 1 = right edge)
const TRACKS := [
	{"id": "pinewood", "name": "Pinewood Loop", "theme": "forest", "width": 8.4, "laps": 3,
		"pts": [[0,0,6],[60,-6,6],[120,4,9],[170,40,14],[178,95,18],[140,130,20],[90,118,22],[55,140,24],[50,190,20],[90,225,16],[80,275,12],[30,290,10],[-30,268,10],[-50,215,12],[-20,170,16],[-10,120,16],[-50,90,12],[-62,40,8],[-40,8,6]],
		"feats": [[0.08, "roll", 1.6], [0.15, "table", 1.9], [0.36, "whoops", 4], [0.5, "stream", 1.0], [0.6, "table", 2.1], [0.74, "roll", 1.8], [0.86, "table", 1.8]],
		"patches": [[0.27, 26, MUD, -1.0, 0.1], [0.68, 40, GRAVEL, -1.0, 1.0]]},
	{"id": "creekside", "name": "Creekside", "theme": "forest", "width": 7.8, "laps": 3,
		"pts": [[0,0,8],[55,14,8],[100,-14,9],[150,-20,8],[190,14,10],[180,62,13],[130,72,11],[96,100,8],[110,146,10],[160,164,14],[170,212,18],[125,240,16],[74,218,12],[34,184,9],[-14,196,10],[-62,180,12],[-72,132,13],[-30,106,11],[-14,70,8],[-52,48,9],[-98,40,10],[-104,-4,10],[-52,-14,9]],
		"feats": [[0.09, "stream", 1.0], [0.21, "double", 1.7], [0.31, "stream", 1.2], [0.43, "table", 2.2], [0.57, "stream", 1.0], [0.66, "log", 0.5], [0.71, "roll", 1.7], [0.83, "stream", 1.1], [0.93, "whoops", 4]],
		"patches": [[0.26, 30, MUD, -0.2, 1.0], [0.52, 26, MUD, -1.0, 0.2], [0.76, 30, GRAVEL, -1.0, 1.0]]},
	{"id": "timberline", "name": "Timberline", "theme": "forest", "width": 5.8, "laps": 1, "tight": true,
		"high": 6, "path": [[62,0,0.4],[48,-72,0.4],[34,-9,0.3],[14,0,0.2],[30,157,0.2],[58,2,0.4],[33,-165,0.8],[17,0,0.8],[41,48,2.2],[36,58,2.3],[49,0,3.5],[51,3,4.1],[60,-1,5.3],[15,-37,1.4],[16,0,1.4],[24,47,2.3],[32,-82,3.0],[25,70,2.3],[19,-32,1.8],[21,51,2.0],[26,-89,2.3],[25,76,2.3],[18,-35,1.5],[11,30,1.0],[16,0,1.3],[22,46,1.8],[32,-80,2.4],[29,69,2.1],[21,-32,1.4],[42,-7,2.4],[14,36,0.7],[18,0,0.9],[54,-62,1.9],[11,-29,0.4],[27,0,1.3],[54,57,2.9],[41,-60,2.5],[15,0,0.9],[31,149,1.9],[56,5,2.9],[34,-151,1.4],[17,0,0.5],[48,1,-0.3],[14,30,-0.2],[20,0,-0.3],[13,-32,-0.2],[20,0,-0.4],[14,0,-0.2],[31,153,-0.6],[52,-6,-0.9],[32,-150,-0.5],[14,0,-0.1],[15,0,0.0],[32,159,0.7],[52,-3,1.5],[32,-149,1.0],[15,0,0.6],[33,-8,1.2],[23,57,1.0],[26,-99,1.1],[22,85,0.9],[20,-39,0.9],[15,0,0.7],[33,155,1.5],[35,-2,1.5],[32,-150,1.5],[22,0,0.9],[14,34,0.6],[19,0,0.8],[21,0,0.8],[30,149,1.1],[47,4,1.6],[32,-147,0.9],[15,0,0.4],[34,0,0.7]],
		"feats": [[0.085, "stream", 1], [0.154, "log", 0.5], [0.223, "table", 1.9], [0.292, "rocks", 0.26], [0.362, "kicker", 1.3], [0.431, "ledge", 1.7], [0.500, "whoops", 4], [0.569, "table", 2], [0.638, "log", 0.5], [0.708, "kicker", 1.5], [0.777, "rocks", 0.24], [0.846, "table", 2.1], [0.915, "whoops", 3]],
		"patches": [[0.123, 28, MUD, -1.0, 1.0], [0.266, 44, ROCK, -1.0, 1.0], [0.410, 28, GRAVEL, -1.0, 1.0], [0.553, 28, MUD, -1.0, 1.0], [0.696, 44, ROCK, -1.0, 1.0], [0.840, 28, MUD, -0.1, 1.0]]},
	{"id": "dunes", "name": "Dune Sea", "theme": "desert", "width": 10.4, "laps": 3,
		"pts": [[0,0,4],[62,16,9],[122,-6,5],[186,12,11],[238,-16,6],[288,18,10],[276,70,5],[218,82,11],[168,60,6],[118,84,12],[128,136,6],[84,172,10],[28,150,5],[-24,170,11],[-76,140,5],[-72,86,9],[-104,40,5],[-58,2,8]],
		"feats": [[0.07, "roll", 2.2], [0.14, "roll", 2.4], [0.21, "table", 2.2], [0.35, "whoops", 6], [0.45, "roll", 2.6], [0.61, "roll", 2.4], [0.68, "table", 2.2], [0.8, "whoops", 5], [0.92, "roll", 2.0]],
		"patches": [[0.11, 34, SAND, -1.0, 0.0], [0.28, 34, SAND, 0.0, 1.0], [0.52, 40, SAND, -1.0, 0.1], [0.74, 34, SAND, -0.1, 1.0]]},
	{"id": "redrock", "name": "Red Rock Canyon", "theme": "desert", "width": 6.2, "laps": 1, "tight": true,
		"high": 60, "path": [[62,0,-0.7],[14,42,-0.3],[24,0,-0.4],[12,-33,-0.2],[28,0,-0.5],[18,43,-0.4],[31,-75,-0.6],[26,64,-0.6],[17,-30,-0.4],[23,-60,-0.5],[24,105,-0.5],[28,-90,-0.6],[19,42,-0.4],[18,-54,-0.3],[24,94,-0.4],[22,-81,-0.4],[17,37,-0.2],[21,-62,-0.3],[29,108,-0.3],[29,-93,0.3],[20,43,0.3],[20,-58,0.3],[31,101,0.6],[22,-87,0.4],[21,40,0.5],[15,0,0.3],[34,-156,0.8],[51,-2,1.0],[31,153,0.6],[15,0,0.2],[36,3,0.5],[14,-30,0.2],[16,0,-0.4],[11,34,-0.4],[19,0,-0.8],[45,63,-2.3],[56,-6,-3.5],[36,-9,-2.5],[61,-4,-4.6],[21,-44,-1.7],[32,77,-2.5],[25,-66,-1.9],[21,30,-1.7],[23,-51,-1.7],[30,89,-2.2],[23,-76,-1.7],[19,35,-1.2],[23,0,-1.5],[31,-154,-1.8],[42,-6,-2.1],[30,140,-1.2],[14,0,-0.4],[15,46,-0.2],[17,0,-0.4],[39,-3,-1.0],[45,-9,-1.5],[22,-49,-0.7],[31,85,-1.2],[24,-73,-0.8],[20,34,-0.8],[16,0,-0.5],[34,-166,-1.1],[46,-4,-1.2],[31,144,-0.5],[15,0,-0.1],[23,-43,-0.2],[32,75,-0.2],[25,-64,-0.2],[21,30,-0.2],[15,30,-0.2],[22,0,-0.3],[36,-8,-0.4],[20,0,-0.2],[31,-156,-0.4],[57,0,-0.8],[33,147,-0.4],[19,0,-0.3],[41,-46,-0.5],[53,-46,-0.6],[42,43,-0.4],[50,-57,-0.4],[34,0,-0.2]],
		"feats": [[0.082, "kicker", 1.3], [0.146, "rocks", 0.28], [0.211, "ledge", 1.9], [0.275, "table", 2.2], [0.339, "whoops", 4], [0.404, "drop", 3.2], [0.468, "kicker", 1.5], [0.532, "ledge", 1.8], [0.596, "rocks", 0.26], [0.661, "table", 2.2], [0.725, "stream", 1], [0.789, "whoops", 5], [0.854, "kicker", 1.4], [0.918, "roll", 1.6]],
		"patches": [[0.123, 44, ROCK, -1.0, 1.0], [0.266, 28, SAND, -1.0, 0.1], [0.410, 44, ROCK, -1.0, 1.0], [0.553, 28, SAND, -1.0, 1.0], [0.696, 28, GRAVEL, -1.0, 1.0], [0.840, 44, ROCK, -1.0, 1.0]]},
	{"id": "oldmine", "name": "Old Mine Pit", "theme": "desert", "width": 8.0, "laps": 3,
		"pts": [[0,0,38],[64,-10,37],[130,6,33],[186,42,28],[228,90,22],[212,142,16],[156,150,10],[112,116,6],[66,88,4],[20,104,6],[22,152,11],[66,182,16],[74,232,21],[28,262,26],[-28,248,31],[-52,198,35],[-46,142,38],[-62,88,40],[-44,30,40]],
		"feats": [[0.07, "roll", 1.6], [0.14, "drop", 3.6], [0.22, "mega", 3.0], [0.38, "table", 2.2], [0.45, "log", 0.5], [0.55, "rocks", 0.26], [0.66, "whoops", 4], [0.8, "double", 1.8], [0.9, "table", 2.0]],
		"patches": [[0.3, 36, GRAVEL, -1.0, 1.0], [0.42, 26, MUD, -1.0, 0.2], [0.6, 34, GRAVEL, -1.0, 1.0], [0.75, 26, SAND, 0.0, 1.0]]},
	{"id": "monsoon", "name": "Monsoon Mudway", "theme": "jungle", "width": 8.4, "laps": 3,
		"pts": [[0,0,6],[52,14,6],[98,-16,8],[148,-8,11],[164,40,14],[126,76,12],[122,122,9],[168,146,8],[180,196,10],[136,230,12],[86,214,10],[62,170,7],[18,152,6],[-26,180,8],[-24,232,10],[-70,262,11],[-116,236,12],[-112,186,11],[-82,146,9],[-106,104,8],[-92,56,7],[-46,40,6],[-36,8,6]],
		"feats": [[0.1, "table", 1.9], [0.24, "stream", 1.1], [0.35, "roll", 1.7], [0.44, "double", 1.6], [0.53, "stream", 1.1], [0.62, "whoops", 4], [0.75, "table", 2.0], [0.86, "log", 0.5]],
		"patches": [[0.06, 24, MUD, -1.0, 0.0], [0.17, 36, MUD, -0.3, 1.0], [0.29, 30, MUD, -1.0, 0.2], [0.4, 30, MUD, -0.1, 1.0], [0.58, 34, MUD, -1.0, 1.0], [0.7, 30, MUD, -1.0, 0.1], [0.82, 30, MUD, 0.0, 1.0]]},
	{"id": "riverrun", "name": "River Run", "theme": "jungle", "width": 6.0, "laps": 1, "tight": true,
		"high": 44, "path": [[62,0,-0.8],[20,-42,-0.3],[31,73,-0.6],[23,-63,-0.4],[20,29,-0.5],[14,-36,-0.3],[24,0,-0.5],[58,72,-1.4],[21,-55,-0.5],[30,96,-0.7],[24,-82,-0.5],[17,38,-0.4],[21,-54,-0.5],[24,94,-0.5],[23,-81,-0.4],[17,37,-0.4],[18,-56,-0.3],[28,98,-0.4],[22,-84,-0.3],[22,39,-0.3],[11,-29,0.0],[18,0,0.1],[57,69,0.3],[21,-47,0.2],[32,82,0.2],[28,-70,0.2],[20,32,0.2],[54,-68,0.4],[11,-36,0.1],[25,0,0.1],[23,43,0.1],[29,-75,-0.1],[30,64,-0.6],[20,-30,-0.5],[23,60,-0.7],[27,-105,-0.8],[26,90,-0.9],[18,-42,-0.6],[60,6,-2.4],[34,4,-1.4],[11,37,-0.5],[22,0,-0.9],[11,29,-0.5],[22,0,-1.0],[22,-48,-0.9],[28,84,-1.2],[30,-72,-1.3],[17,33,-0.7],[13,-28,-0.6],[17,0,-0.6],[19,-39,-0.8],[30,68,-1.1],[26,-58,-0.9],[20,27,-0.6],[32,1,-0.9],[21,0,-0.6],[33,152,-0.7],[46,0,-0.4],[34,-152,-0.4],[21,0,-0.2],[20,-54,-0.3],[30,94,-0.4],[25,-81,-0.4],[18,37,-0.3],[15,37,-0.2],[24,0,-0.4],[49,-62,-0.9],[22,49,-0.4],[28,-85,-0.5],[29,73,-0.5],[16,-34,-0.3],[11,-39,-0.2],[20,0,-0.3],[22,47,-0.4],[29,-82,-0.5],[24,70,-0.3],[18,-32,-0.3],[53,-1,-0.7],[48,48,-0.5],[34,0,-0.3]],
		"feats": [[0.082, "stream", 1.1], [0.146, "kicker", 1.3], [0.211, "stream", 1.2], [0.275, "table", 1.9], [0.339, "log", 0.5], [0.404, "ledge", 1.6], [0.468, "stream", 1.2], [0.532, "whoops", 4], [0.596, "table", 2.1], [0.661, "stream", 1.1], [0.725, "log", 0.5], [0.789, "kicker", 1.4], [0.854, "stream", 1.1], [0.918, "whoops", 3]],
		"patches": [[0.123, 28, MUD, -1.0, 1.0], [0.266, 28, MUD, -1.0, 0.1], [0.410, 28, MUD, -0.1, 1.0], [0.553, 28, MUD, -1.0, 1.0], [0.696, 28, GRAVEL, -1.0, 1.0], [0.840, 28, MUD, -0.1, 1.0]]},
	{"id": "fernfalls", "name": "Fern Falls", "theme": "jungle", "width": 7.8, "laps": 3,
		"pts": [[0,-112,33],[86,-98,29],[122,-27,25],[127,50,21],[59,99,17],[-24,122,13],[-93,75,9],[-128,20,6],[-112,-34,4],[-66,-34,5],[-58,10,8],[-42,48,12],[2,58,16],[54,47,20],[65,0,24],[54,-47,28],[2,-58,32],[-42,-84,33]],
		"feats": [[0.08, "drop", 3.4], [0.17, "table", 2.2], [0.26, "stream", 1.1], [0.34, "mega", 3.0], [0.44, "drop", 3.2], [0.53, "stream", 1.2], [0.67, "roll", 1.7], [0.74, "whoops", 4], [0.83, "log", 0.5], [0.92, "table", 1.9]],
		"patches": [[0.13, 30, MUD, -1.0, 0.0], [0.39, 32, MUD, -0.1, 1.0], [0.6, 30, MUD, -1.0, 0.3], [0.79, 28, ROCK, -1.0, 1.0]]},
	{"id": "glacier", "name": "Glacier Lake", "theme": "snow", "width": 9.4, "laps": 3,
		"pts": [[0,0,10],[70,-26,10],[150,-30,11],[222,-4,13],[262,54,16],[258,124,19],[206,164,18],[158,136,15],[118,96,12],[66,104,10],[52,152,10],[90,196,12],[84,246,14],[26,262,14],[-26,230,13],[-44,174,12],[-34,112,11],[-54,54,10]],
		"feats": [[0.07, "table", 2.0], [0.16, "roll", 2.0], [0.25, "mega", 3.0], [0.37, "stream", 1.0], [0.44, "table", 2.2], [0.57, "whoops", 5], [0.7, "roll", 2.0], [0.77, "double", 1.8], [0.9, "table", 2.0]],
		"patches": [[0.12, 40, ICE, -1.0, 0.1], [0.32, 40, ICE, 0.0, 1.0], [0.5, 56, ICE, -1.0, 1.0], [0.83, 40, ICE, -1.0, 0.2]]},
	{"id": "whiteout", "name": "Whiteout Ridge", "theme": "snow", "width": 8.4, "laps": 3,
		"pts": [[0,0,12],[58,-20,17],[120,-10,25],[150,42,33],[116,86,39],[122,138,45],[172,164,50],[230,150,53],[272,184,50],[262,238,43],[208,256,37],[152,240,32],[96,252,27],[42,232,22],[34,180,18],[-4,142,16],[-54,124,14],[-68,72,13],[-46,22,12]],
		"feats": [[0.08, "roll", 1.7], [0.22, "table", 1.9], [0.38, "whoops", 4], [0.47, "table", 2.2], [0.55, "drop", 3.6], [0.63, "table", 2.3], [0.71, "drop", 3.4], [0.81, "double", 1.8], [0.9, "stream", 1.0]],
		"patches": [[0.16, 34, ROCK, -1.0, 1.0], [0.32, 34, ICE, -1.0, 0.0], [0.6, 30, ICE, 0.1, 1.0], [0.86, 34, ICE, -1.0, 0.1]]},
	{"id": "frostpeak", "name": "Frostpeak Descent", "theme": "snow", "width": 5.8, "laps": 1, "tight": true,
		"high": 128, "path": [[62,0,-1.8],[14,0,-0.5],[29,-160,-1.2],[40,-4,-1.8],[30,144,-1.5],[20,0,-1.0],[21,0,-1.1],[32,-148,-1.7],[49,1,-2.6],[33,154,-1.6],[15,0,-0.7],[44,-9,-1.9],[18,50,-0.7],[24,-87,-0.8],[27,75,-0.8],[17,-35,-0.3],[21,0,0.1],[34,-154,0.3],[52,3,0.5],[32,144,0.4],[16,0,0.1],[24,58,0.2],[31,-101,0.3],[30,87,-0.2],[20,-40,-0.8],[44,44,-2.1],[45,68,-2.7],[55,-6,-3.8],[31,-3,-2.4],[12,-37,-0.9],[17,0,-1.4],[54,1,-4.6],[15,-41,-1.3],[30,0,-2.6],[58,4,-5.1],[34,0,-3.0],[36,7,-3.0],[62,6,-5.0],[11,-34,-0.8],[16,0,-1.2],[57,-78,-3.9],[49,2,-2.7],[47,42,-2.1],[19,53,-0.4],[24,-92,-0.1],[22,79,-0.2],[22,-37,-0.2],[19,56,-0.2],[26,-98,-0.3],[27,84,-0.2],[19,-39,-0.2],[17,0,-0.2],[32,150,-0.2],[53,6,-1.4],[32,-146,-1.5],[14,0,-0.7],[21,0,-1.2],[34,151,-2.0],[57,-4,-3.8],[34,-158,-2.5],[19,0,-1.5],[23,0,-1.8],[32,150,-2.5],[49,-1,-4.0],[32,-162,-2.6],[15,0,-1.2],[33,5,-2.6],[43,-9,-3.3],[18,57,-1.4],[29,-99,-2.1],[28,85,-1.9],[20,-39,-1.3],[62,9,-3.5],[43,62,-2.0],[34,0,-1.3]],
		"feats": [[0.080, "kicker", 1.3], [0.140, "ledge", 1.8], [0.200, "rocks", 0.24], [0.260, "ledge", 2], [0.320, "drop", 3.4], [0.380, "table", 2.2], [0.440, "whoops", 4], [0.500, "ledge", 1.9], [0.560, "mega", 2.8], [0.620, "roll", 1.6], [0.680, "stream", 1], [0.740, "kicker", 1.5], [0.800, "ledge", 1.7], [0.860, "whoops", 3], [0.920, "kicker", 1.4]],
		"patches": [[0.123, 28, ICE, -1.0, 1.0], [0.266, 44, ROCK, -1.0, 1.0], [0.410, 28, ICE, -0.1, 1.0], [0.553, 28, ICE, -1.0, 1.0], [0.696, 44, ROCK, -1.0, 1.0], [0.840, 28, ICE, -0.1, 1.0]]},
	{"id": "blackcone", "name": "Black Cone", "theme": "volcano", "width": 8.4, "laps": 3,
		"pts": [[0,0,14],[72,-14,17],[142,-2,23],[200,40,31],[222,106,40],[202,172,46],[146,208,44],[84,204,40],[52,160,44],[86,122,50],[74,78,48],[22,72,40],[-20,108,33],[-26,164,27],[-66,196,21],[-112,172,17],[-124,116,15],[-104,58,14],[-56,18,13]],
		"feats": [[0.07, "table", 2.0], [0.15, "lava", 1.6], [0.25, "rocks", 0.24], [0.33, "roll", 1.8], [0.45, "table", 2.2], [0.6, "drop", 3.6], [0.69, "lava", 1.6], [0.77, "whoops", 5], [0.87, "mega", 3.0]],
		"patches": [[0.2, 30, GRAVEL, -1.0, 1.0], [0.39, 30, ROCK, -1.0, 1.0], [0.55, 26, ROCK, -1.0, 1.0], [0.82, 34, GRAVEL, -1.0, 1.0]]},
	{"id": "emberline", "name": "Emberline", "theme": "volcano", "width": 6.0, "laps": 1, "tight": true,
		"high": 74, "path": [[62,0,-1.6],[16,0,-0.5],[34,-156,-1.2],[34,3,-1.4],[32,141,-1.4],[17,0,-0.8],[21,46,-1.0],[27,-80,-1.3],[28,69,-1.4],[20,-32,-1.0],[46,-7,-2.3],[38,65,-1.9],[13,-42,-0.7],[27,0,-1.3],[23,-60,-1.1],[28,105,-1.3],[23,-90,-1.0],[16,42,-0.6],[13,-43,-0.5],[30,0,-1.2],[12,44,-0.4],[25,0,-0.8],[22,-45,-0.6],[30,78,-0.7],[26,-67,0.3],[18,31,0.3],[42,-6,0.7],[42,66,0.9],[22,0,0.6],[29,-152,0.6],[40,-3,0.9],[30,159,0.6],[12,0,0.3],[23,-55,0.4],[28,96,0.3],[27,-82,-0.4],[19,38,-0.7],[21,0,-0.8],[29,-157,-1.3],[55,-4,-2.9],[32,144,-1.9],[21,0,-1.4],[18,-50,-1.1],[31,87,-2.0],[25,-75,-1.7],[22,35,-1.4],[15,-42,-1.0],[23,0,-1.5],[21,54,-1.3],[31,-94,-1.8],[26,81,-1.5],[21,-37,-1.1],[12,36,-0.6],[23,0,-1.1],[22,0,-0.9],[29,-153,-1.0],[34,-2,-0.7],[33,140,-0.6],[17,0,-0.4],[62,5,-1.4],[52,-58,-1.5],[14,43,-0.4],[20,0,-0.6],[19,53,-0.6],[30,-92,-1.0],[29,79,-0.9],[18,-37,-0.6],[57,52,-1.9],[15,-40,-0.5],[27,0,-0.9],[23,-48,-0.7],[30,84,-0.9],[29,-72,-0.8],[21,33,-0.6],[22,-47,-0.5],[24,82,-0.6],[29,-70,-0.6],[16,32,-0.3],[34,0,-0.5]],
		"feats": [[0.085, "kicker", 1.3], [0.154, "rocks", 0.26], [0.223, "ledge", 1.8], [0.292, "lava", 1.5], [0.362, "whoops", 3], [0.431, "table", 2], [0.500, "rocks", 0.26], [0.569, "ledge", 1.8], [0.638, "lava", 1.6], [0.708, "kicker", 1.5], [0.777, "roll", 1.6], [0.846, "table", 2], [0.915, "whoops", 3]],
		"patches": [[0.123, 44, ROCK, -1.0, 1.0], [0.266, 28, GRAVEL, -1.0, 1.0], [0.410, 44, ROCK, -1.0, 1.0], [0.553, 28, GRAVEL, -1.0, 1.0], [0.696, 44, ROCK, -1.0, 1.0], [0.840, 28, GRAVEL, -1.0, 1.0]]},
	{"id": "arena", "name": "Midnight Arena", "theme": "arena", "width": 10.0, "laps": 4,
		"pts": [[0,0,2],[40,0,2],[80,2,2],[110,20,2],[108,52,2],[78,62,2],[34,60,2],[-6,62,2],[-34,82,2],[-18,110,2],[24,112,2],[72,108,2],[110,122,2],[108,156,2],[70,166,2],[14,164,2],[-46,164,2],[-88,148,2],[-94,104,2],[-84,54,2],[-62,14,2],[-30,0,2]],
		"feats": [[0.07, "table", 2.0], [0.22, "whoops", 6], [0.28, "double", 1.9], [0.41, "table", 2.2], [0.46, "double", 1.9], [0.6, "mega", 3.2], [0.67, "whoops", 7], [0.82, "table", 2.2], [0.9, "roll", 1.8]],
		"patches": [[0.35, 22, SAND, -1.0, 1.0], [0.77, 22, MUD, -1.0, 0.1]]},
	{"id": "elkpass", "name": "Elk Pass", "theme": "wild", "width": 4.8, "laps": 1, "tight": true,
		"high": 12, "path": [[62,0,0.8],[21,0,0.4],[30,-161,0.5],[43,6,0.9],[32,160,0.7],[20,0,0.5],[14,0,0.3],[31,-155,0.6],[34,3,0.6],[32,165,0.4],[13,0,0.2],[19,-45,0.4],[24,78,1.1],[28,-67,1.6],[21,31,1.4],[20,39,1.4],[32,-68,2.4],[29,58,2.4],[21,-27,1.8],[18,-49,1.6],[26,85,2.5],[23,-73,2.2],[16,34,1.6],[20,0,2.0],[32,-165,3.4],[44,-4,4.7],[30,163,3.2],[22,0,2.4],[17,0,1.9],[30,-155,3.2],[58,4,6.1],[34,142,3.5],[21,0,2.1],[60,8,5.5],[40,76,3.4],[20,0,1.5],[31,-159,2.2],[50,1,3.0],[32,154,1.6],[16,0,0.2],[35,-4,0.7],[18,-53,0.5],[31,92,0.8],[23,-79,0.6],[20,37,0.5],[19,-54,0.4],[29,94,0.0],[30,-81,-1.5],[20,37,-1.2],[40,2,-2.8],[13,-39,-1.0],[28,0,-2.3],[19,-47,-1.7],[25,82,-2.3],[24,-70,-2.3],[16,32,-1.5],[12,-41,-1.2],[21,0,-2.1],[22,-59,-2.2],[27,103,-2.6],[28,-88,-2.7],[17,41,-1.5],[14,-44,-1.3],[22,0,-1.8],[19,45,-1.6],[32,-78,-2.3],[23,67,-1.5],[19,-31,-1.0],[14,29,-0.7],[29,0,-0.9],[44,60,-1.3],[45,-4,-1.6],[16,0,-0.7],[34,-158,-1.5],[38,5,-1.8],[32,160,-1.5],[12,0,-0.6],[56,-75,-2.7],[14,28,-0.6],[19,0,-0.9],[22,49,-0.9],[30,-85,-1.2],[29,73,-1.0],[20,-34,-0.6],[34,0,-0.8]],
		"feats": [[0.080, "log", 0.5], [0.140, "stream", 1], [0.200, "roll", 1.2], [0.260, "rocks", 0.28], [0.320, "log", 0.5], [0.380, "kicker", 1.3], [0.440, "rocks", 0.26], [0.500, "table", 1.8], [0.560, "ledge", 2], [0.620, "whoops", 3], [0.680, "ledge", 1.8], [0.740, "log", 0.5], [0.800, "kicker", 1.5], [0.860, "stream", 1], [0.920, "roll", 1.3]],
		"patches": [[0.117, 28, MUD, -1.0, 1.0], [0.240, 44, ROCK, -1.0, 1.0], [0.363, 28, GRAVEL, -1.0, 1.0], [0.485, 44, ROCK, -1.0, 1.0], [0.608, 28, MUD, -1.0, 0.1], [0.731, 44, ROCK, -1.0, 1.0], [0.854, 28, MUD, -1.0, 1.0]]},
	{"id": "wolfcreek", "name": "Wolf Creek", "theme": "wild", "width": 4.6, "laps": 1, "tight": true,
		"high": 30, "path": [[62,0,-0.8],[32,-4,-0.6],[39,2,-0.8],[59,2,-1.3],[19,0,-0.5],[31,159,-0.7],[40,-3,-0.9],[31,-147,-0.7],[20,0,-0.4],[50,68,-0.8],[21,0,-0.3],[33,-162,-0.2],[45,-1,0.2],[34,158,0.1],[22,0,0.1],[31,0,0.2],[20,0,0.1],[29,-152,0.2],[37,-5,0.2],[32,143,0.2],[20,0,0.1],[52,-56,0.3],[17,0,0.0],[31,-164,0.2],[36,-2,0.1],[30,151,-0.4],[22,0,-0.4],[12,-43,-0.3],[25,0,-0.7],[14,0,-0.3],[32,163,-1.0],[50,-5,-1.7],[33,-141,-1.2],[19,0,-0.6],[54,70,-1.9],[23,-46,-0.7],[25,80,-0.8],[22,-69,-0.6],[16,32,-0.4],[56,-66,-1.0],[18,0,0.1],[33,149,0.2],[56,1,0.5],[31,-159,0.4],[20,0,0.2],[14,40,0.1],[16,0,0.2],[18,54,0.2],[26,-94,0.3],[26,81,0.4],[17,-37,0.1],[13,38,0.2],[30,0,0.3],[54,-62,0.5],[17,0,0.1],[31,148,0.2],[45,-6,-0.5],[30,-159,-0.5],[22,0,-0.4],[11,46,-0.2],[22,0,-0.5],[12,38,-0.2],[17,0,-0.4],[50,-77,-1.1],[18,56,-0.5],[30,-98,-0.7],[22,84,-0.5],[16,-39,-0.3],[23,42,-0.5],[31,-73,-0.6],[24,63,-0.4],[21,-29,-0.3],[34,0,-0.4]],
		"feats": [[0.082, "stream", 1], [0.146, "log", 0.5], [0.211, "stream", 1.2], [0.275, "kicker", 1.3], [0.339, "rocks", 0.26], [0.404, "stream", 1.1], [0.468, "ledge", 1.6], [0.532, "log", 0.5], [0.596, "whoops", 3], [0.661, "stream", 1.2], [0.725, "table", 1.8], [0.789, "rocks", 0.24], [0.854, "roll", 1.2], [0.918, "whoops", 3]],
		"patches": [[0.117, 28, MUD, -1.0, 1.0], [0.240, 28, MUD, -1.0, 0.1], [0.363, 28, GRAVEL, -1.0, 1.0], [0.485, 28, MUD, -1.0, 1.0], [0.608, 28, MUD, -1.0, 0.1], [0.731, 44, ROCK, -1.0, 1.0], [0.854, 28, MUD, -1.0, 1.0]]},
	{"id": "brokenridge", "name": "Broken Ridge", "theme": "wild", "width": 5.0, "laps": 1, "tight": true,
		"high": 64, "path": [[62,0,2.5],[21,-46,1.1],[32,80,1.8],[30,-69,1.9],[17,32,1.2],[15,43,1.0],[23,0,1.7],[57,-46,4.3],[23,0,1.8],[34,164,2.7],[35,4,2.8],[32,-155,2.5],[16,0,1.3],[50,-2,3.6],[47,75,3.2],[21,-55,1.3],[30,96,1.7],[24,-82,1.3],[21,38,0.9],[32,2,1.2],[15,-31,0.1],[17,0,-0.2],[37,1,-0.4],[56,-1,-1.0],[42,-66,-0.8],[22,49,-0.4],[32,-85,-0.6],[29,73,-0.6],[22,-34,-0.4],[20,0,-0.4],[31,148,-0.4],[46,-5,-0.6],[34,-155,0.4],[15,0,0.4],[58,1,2.0],[12,43,0.4],[27,0,1.2],[35,0,1.6],[52,68,2.4],[55,-72,2.4],[55,1,2.0],[41,1,1.0],[12,39,-0.2],[29,0,-1.5],[23,0,-1.4],[34,-158,-2.4],[45,2,-3.7],[29,160,-2.6],[22,0,-2.1],[11,-35,-1.1],[23,0,-2.3],[18,-56,-1.9],[25,98,-2.6],[25,-84,-2.7],[22,39,-2.3],[34,-7,-3.7],[22,48,-2.3],[26,-84,-2.7],[27,72,-2.8],[16,-33,-1.6],[56,7,-5.1],[60,8,-4.7],[17,0,-1.2],[29,-158,-1.7],[57,-6,-2.4],[29,160,-1.4],[13,0,-0.7],[41,2,-2.5],[20,-45,-1.3],[24,78,-1.7],[29,-67,-2.2],[19,31,-1.5],[20,-56,-1.5],[28,98,-2.3],[25,-84,-1.9],[22,39,-1.8],[48,-43,-3.6],[42,3,-2.9],[48,44,-2.8],[12,-44,-0.7],[18,0,-0.8],[34,0,-1.3]],
		"feats": [[0.078, "kicker", 1.2], [0.134, "rocks", 0.3], [0.191, "log", 0.5], [0.247, "ledge", 1.8], [0.303, "kicker", 1.5], [0.359, "rocks", 0.28], [0.416, "roll", 1.6], [0.472, "ledge", 2.2], [0.528, "drop", 3.4], [0.584, "rocks", 0.26], [0.641, "ledge", 2], [0.697, "table", 2.2], [0.753, "whoops", 4], [0.809, "stream", 1], [0.866, "ledge", 1.7], [0.922, "kicker", 1.5]],
		"patches": [[0.117, 44, ROCK, -1.0, 1.0], [0.240, 44, ROCK, -1.0, 1.0], [0.363, 28, GRAVEL, -1.0, 1.0], [0.485, 44, ROCK, -1.0, 1.0], [0.608, 44, ROCK, -1.0, 1.0], [0.731, 28, MUD, -0.1, 1.0], [0.854, 44, ROCK, -1.0, 1.0]]},
	{"id": "school", "name": "Training Ground", "theme": "forest", "width": 11.0, "laps": 2, "school": true,
		"pts": [[0,0,3],[60,-3,3],[120,2,3],[160,30,3.5],[152,74,4],[104,94,4],[40,90,3.5],[-30,94,3],[-86,84,3],[-106,46,3],[-84,8,3],[-40,0,3]],
		"feats": [[0.14, "table", 1.8], [0.46, "roll", 1.6], [0.58, "mega", 2.6], [0.92, "whoops", 3]],
		"patches": [[0.36, 22, MUD, -1.0, 0.0], [0.74, 22, SAND, 0.0, 1.0]]},
]

## "open" = may be ridden from the start (it does not hold up the climb: the cup after it asks for the one before it).
## "top" / "skill" = how the rivals ride there. Reversed bends ("mirror") and extra laps keep a course fresh in a later cup.
const CUPS := [
	{"id": "backwoods", "name": "Backwoods Cup", "tracks": [0, 1, 2], "class": 0, "top": 22.5, "skill": 0.86},
	{"id": "wilderness", "name": "Wilderness Cup", "tracks": [15, 16, 17], "class": 0, "top": 23.5, "skill": 0.9, "open": true},
	{"id": "canyon", "name": "Canyon Cup", "tracks": [3, 4, 5], "class": 0, "top": 23.5, "skill": 0.9},
	{"id": "monsoon", "name": "Monsoon Cup", "tracks": [6, 7, 8], "class": 1, "top": 25.0, "skill": 0.93},
	{"id": "summit", "name": "Summit Cup", "tracks": [9, 10, 11], "class": 1, "top": 26.5, "skill": 0.96},
	{"id": "inferno", "name": "Inferno Cup", "tracks": [12, 14, 13], "class": 2, "top": 28.0, "skill": 0.98},
	{"id": "masters", "name": "Throttle Masters", "tracks": [2, 5, 8, 11, 14], "class": 2, "top": 29.5, "skill": 1.0, "mirror": true},
]
const SCHOOL := 18
## Raise it when a course changes its shape: best times, saved races and online tables made on other courses then end.
const GEO := 2

## The cup whose top three opens cup `i`, or -1.
static func key_cup(i: int) -> int:
	if i <= 0 or bool(CUPS[i].get("open", false)):
		return -1
	i -= 1
	while i > 0 and bool(CUPS[i].get("open", false)):
		i -= 1
	return i

static func cup_index(id: String) -> int:
	for i in CUPS.size():
		if str(CUPS[i].id) == id:
			return i
	return 0

## A one-way race from A to B? (Without building the course.)
static func one_way(ti: int) -> bool:
	return TRACKS[ti].has("path")

static func metres(ti: int) -> int:
	var m := 0.0
	for p in TRACKS[ti].get("path", []):
		m += float(p[0])
	return int(m)

static func count() -> int:
	return TRACKS.size()

## How many can be raced (the training ground is only for practice).
static func races() -> int:
	return TRACKS.size() - 1

## Practice: a lap this quick (seconds, Normal speed) is worth gold; silver and bronze leave a little more time.
## Measured with the computer's best rider, alone (tools/test_throttle.gd -- --tracks=a-b --laps): its best lap plus 2%.
const GOLD := {"pinewood": 52.9, "creekside": 62.5, "timberline": 94.4, "dunes": 56.5, "redrock": 93.6, "oldmine": 57.7, "monsoon": 62.9, "riverrun": 87.2, "fernfalls": 59.5, "glacier": 64.5, "whiteout": 60.6, "frostpeak": 103.3, "blackcone": 64.7, "emberline": 92.9, "arena": 48.2, "elkpass": 97.8, "wolfcreek": 94.9, "brokenridge": 105.3, "school": 32.7}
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
		"kicker": return 22.0
		"ledge": return 14.0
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
const LEDGE_M := 1.4            # metres a ledge falls over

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
		"kicker":                    # a short natural lip
			return size * (_ramp(s / 6.0) if s < 6.0 else (1.0 if s < 7.0 else 1.0 - _ease((s - 7.0) / 15.0)))
		"ledge":                     # a step down in the rock: the trail goes on lower (build() lowers it); a low lip before it
			return 0.3 * (_ramp(s / 6.0) if s < 6.0 else 1.0 - clampf((s - 6.0) / LEDGE_M, 0.0, 1.0))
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

## Neighbours: round the ring on a lap course, stopping at the ends of a one-way one.
static func _ix(i: int, n: int, ring: bool) -> int:
	return posmod(i, n) if ring else clampi(i, 0, n - 1)

## The bare centre line, one point a metre: [points, metres between them].
static func _ring_line(src: Dictionary, flip: float) -> Array:
	var p: Array = src.pts
	var np := p.size()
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
	return [pos, gap]

static func _path_line(src: Dictionary, flip: float) -> Array:
	var pos := PackedVector3Array()
	var y := float(src.high)
	for i in RUN_UP:
		pos.append(Vector3(float(i - RUN_UP), y, 0.0))
	var a := 0.0
	var at_ := Vector2.ZERO
	pos.append(Vector3(0, y, 0))
	for q in src.path:
		var m := int(q[0])
		for k in m:
			a += deg_to_rad(float(q[1])) * flip / m
			at_ += Vector2.from_angle(a)
			y += float(q[2]) / m
			pos.append(Vector3(at_.x, y, at_.y))
	for i in RUN_OUT:
		at_ += Vector2.from_angle(a)
		pos.append(Vector3(at_.x, y, at_.y))
	return [pos, 1.0]

static func build(index: int, mirror: bool = false) -> Dictionary:
	var src: Dictionary = TRACKS[index]
	var ring: bool = not src.has("path")
	var flip := -1.0 if mirror else 1.0
	var got: Array = _ring_line(src, flip) if ring else _path_line(src, flip)
	var pos: PackedVector3Array = got[0]
	var gap: float = got[1]
	var n := pos.size()
	var up := 0 if ring else RUN_UP                 # the gate's sample while building; at the end it becomes 0
	var course := n if ring else n - RUN_UP - RUN_OUT - 6      # metres from the gate to the finish
	for pass_i in 6:
		pos = _smooth(pos, 3, pass_i < 4, true, ring)
	for pass_i in 3:
		pos = _smooth(pos, 7, true, false, ring)
	var dir := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var a := pos[_ix(i - 2, n, ring)]
		var b := pos[_ix(i + 2, n, ring)]
		var d := Vector2(b.x - a.x, b.z - a.z).normalized()
		dir.append(d)
		right.append(Vector2(-d.y, d.x))
	var curv := PackedFloat32Array()        # + bends right
	for i in n:
		curv.append(dir[_ix(i - 3, n, ring)].angle_to(dir[_ix(i + 3, n, ring)]) / (6.0 * gap))
	var base := PackedFloat32Array()        # the trail without its features
	for v in pos:
		base.append(v.y)
	# ---- how wide: a tight trail opens up and closes in; at the gate there is room for six beside each other
	var tight: bool = src.get("tight", false)
	var half: float = float(src.width) / 2.0
	var side_m := TIGHT_SHOULDER if tight else SHOULDER
	var hw := PackedFloat32Array()
	var lim := PackedFloat32Array()
	for i in n:
		var m := float(i - up)
		var k := (0.20 if tight else 0.09) * (sin(m * 0.047 + index) + 0.6 * sin(m * 0.113 + index * 2.0)) / 1.6
		var from_gate := absf(m) if not ring else minf(m, n - m)
		var w := half * (1.0 + k)
		w = lerpf(maxf(w, 4.7), w, smoothstep(16.0, 60.0, from_gate))
		if not ring:
			w = lerpf(w, maxf(w, 4.2), smoothstep(course - 40.0, course - 8.0, m))
		hw.append(w)
		lim.append(w + side_m)
	# ---- features: each on the straightest free stretch near where it was asked for
	var lift := PackedFloat32Array()
	lift.resize(n)
	var taken := PackedByteArray()
	taken.resize(n)
	if ring:
		for i in range(-48, 40):
			taken[posmod(i, n)] = 1
	else:
		for i in n:
			if i < up + 34 or i > up + course - 16:
				taken[i] = 1
	var busy := PackedFloat32Array()         # where the shape of a feature rules: no other bumps there
	busy.resize(n)
	var feats: Array = []
	for f in src.feats:
		var kind := str(f[1])
		var size := float(f[2])
		var len_m := feat_len(kind, size)
		var room := int(ceil(len_m / gap))
		var flies: bool = kind not in ["roll", "rocks", "log", "stream", "whoops"]
		var after := (10 if kind in ["kicker", "ledge"] else 14) if flies else 0       # a landing needs room before a bend
		var best := -1
		var best_bad := INF
		for off in range(-90, 91, 3):
			var s0 := up + int(float(f[0]) * course) + off
			if ring:
				s0 = posmod(s0, n)
			elif s0 < 6 or s0 + room + after + 4 >= n:
				continue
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
			if tight and kind not in ["roll", "rocks", "log"]:       # tight trails: nowhere straight enough = leave it out
				if absf((dir[posmod(s0 + room / 4, n)] as Vector2).angle_to(dir[posmod(s0 + room, n)])) > (0.40 if flies else 0.62):
					continue
			var bad := bend * (1.0 if flies else 0.6) + absf(off) * 0.0012
			if bad < best_bad:
				best_bad = bad
				best = s0
		if best < 0:
			continue
		for k in range(-6, room + mini(after, 8) + 4):
			taken[posmod(best + k, n)] = 1
		for k in range(-10, room + after + 6):
			busy[posmod(best + k, n)] = 1.0
		for k in range(room + 1):
			lift[posmod(best + k, n)] = feat_h(kind, size, minf(k * gap, len_m))
		feats.append({"kind": kind, "size": size, "i": best, "n": room, "bend": absf((dir[posmod(best + room / 4, n)] as Vector2).angle_to(dir[posmod(best + room, n)]))})
	feats.sort_custom(func(a, b): return a.i < b.i)
	# a ledge: everything after it lies lower
	for f in feats:
		if f.kind == "ledge" and not ring:
			for j in range(int(f.i), n):
				base[j] -= float(f.size) * clampf((float(j - int(f.i)) * gap - 6.0) / LEDGE_M, 0.0, 1.0)
	# ---- the ground is never quite flat: long humps and dips, and the whole trail leans to one side or the other
	for i in range(0, n):
		if (i - up < 26 and i - up > -RUN_UP) or (not ring and i > up + course - 30) or (ring and n - i < 14):
			busy[i] = 1.0
	for pass_i in 3:
		var out := busy.duplicate()
		for i in n:
			out[i] = (busy[_ix(i - 5, n, ring)] + busy[i] * 2.0 + busy[_ix(i + 5, n, ring)]) / 4.0
		busy = out
	var rug := 0.0 if src.get("flat", false) or src.get("school", false) or src.theme == "arena" else (1.0 if src.theme == "wild" else (0.8 if tight else 0.4))
	var cam := PackedFloat32Array()          # metres up per metre to the right
	for i in n:
		var m := float(i - up) * gap
		var free := 1.0 - clampf(busy[i] * 1.2, 0.0, 1.0)
		if ring:                             # it has to meet itself again: whole waves only
			m = float(i) / n * TAU
			var turns := roundf(n / 118.0)
			base[i] += rug * free * (0.30 * sin(m * turns * 4.0 + index) + 0.16 * sin(m * turns * 7.0 + index * 2.3))
			cam.append(rug * free * 0.06 * sin(m * turns * 1.0 + index * 1.7))
		else:
			base[i] += rug * free * (0.27 * sin(m * 0.213 + index) + 0.15 * sin(m * 0.389 + index * 2.3) + 0.10 * sin(m * 0.097))
			cam.append(rug * free * (0.065 * sin(m * 0.052 + index * 1.7) + 0.03 * sin(m * 0.171)))
	# streams lie level: the trail beside them is eased onto one height first
	for f in feats:
		if f.kind in ["stream", "lava"]:
			var level: float = base[posmod(int(f.i) + int(f.n) / 2, n)]
			for k in range(-18, int(f.n) + 19):
				var w := smoothstep(-18.0, 0.0, k) * (1.0 - smoothstep(float(f.n), float(f.n) + 18.0, k))
				var j := posmod(int(f.i) + k, n)
				base[j] = lerpf(base[j], level, w)
				cam[j] *= 1.0 - w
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
		berm.append(-signf(c) * clampf((absf(c) - 1.0 / 62.0) * 62.0, 0.0, 1.0) * (1.05 if tight else 1.35) if not src.get("flat", false) else 0.0)
	for pass_i in 5:
		var out := berm.duplicate()
		for i in n:
			out[i] = (berm[_ix(i - 3, n, ring)] + berm[i] * 2.0 + berm[_ix(i + 3, n, ring)]) / 4.0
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
		var s0 := up + int(float(pt[0]) * course)
		for k in int(pt[1]):
			var j := posmod(s0 + k, n)
			# rounded ends
			var u := clampf(minf(k, int(pt[1]) - k) / 6.0, 0.0, 1.0)
			var mid := (float(pt[3]) + float(pt[4])) / 2.0
			kind_of[j] = int(pt[2])
			from[j] = lerpf(mid, float(pt[3]), sqrt(u)) * hw[j] - (0.6 if float(pt[3]) <= -1.0 else 0.0)
			to[j] = lerpf(mid, float(pt[4]), sqrt(u)) * hw[j] + (0.6 if float(pt[4]) >= 1.0 else 0.0)
			if mirror:
				var x := from[j]
				from[j] = -to[j]
				to[j] = -x
	# ---- checkpoints: at the quarters of a lap, five on the way of a one-way course; never on a feature
	var checks: Array = []
	for q in ([0.25, 0.5, 0.75] if ring else [0.17, 0.33, 0.5, 0.67, 0.83]):
		var j := up + int(q * course)
		while lift[j % n] != 0.0 or lift[(j + 3) % n] != 0.0 or wet[j % n] != 0:
			j += 1
		checks.append(j % n)
	if not ring:                             # turn everything so that the gate is sample 0
		pos = _turn3(pos, up)
		dir = _turn2(dir, up)
		right = _turn2(right, up)
		base = _turn1(base, up)
		lift = _turn1(lift, up)
		curv = _turn1(curv, up)
		berm = _turn1(berm, up)
		cam = _turn1(cam, up)
		hw = _turn1(hw, up)
		lim = _turn1(lim, up)
		from = _turn1(from, up)
		to = _turn1(to, up)
		wet = wet.slice(up) + wet.slice(0, up)
		open = open.slice(up) + open.slice(0, up)
		kind_of = kind_of.slice(up) + kind_of.slice(0, up)
		for f in feats:
			f.i = posmod(int(f.i) - up, n)
			if f.has("mid"):
				f.mid = posmod(int(f.mid) - up, n)
		for k in checks.size():
			checks[k] = posmod(int(checks[k]) - up, n)
	return {"g": _pack(n, [base, lift, berm, cam, hw, lim], open), "index": index, "id": src.id, "name": src.name, "theme": src.theme, "mirror": mirror, "width": float(src.width), "half": half, "limit": half + side_m, "hw": hw, "lim": lim, "cam": cam, "carve": 0.42 if tight else 0.12, "tight": tight,
		"way": not ring, "fin": n if ring else course, "end": n if ring else course + RUN_OUT + 6, "laps": int(src.laps), "n": n, "step": gap, "length": course * gap, "pos": pos, "base": base, "lift": lift, "dir": dir, "right": right, "curv": curv, "berm": berm,
		"feats": feats, "wet": wet, "open": open, "kind": kind_of, "from": from, "to": to, "checks": checks, "main": int(BASE[src.theme][0]), "side": int(BASE[src.theme][1]), "school": bool(src.get("school", false))}

## The values ground() needs, side by side: base, lift, berm, cam, hw, lim, open, (free).
const G_N := 8

static func _pack(n: int, list: Array, open: PackedByteArray) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(n * G_N)
	for k in list.size():
		var a: PackedFloat32Array = list[k]
		for i in n:
			g[i * G_N + k] = a[i]
	for i in n:
		g[i * G_N + 6] = float(open[i])
	return g

static func _turn1(a: PackedFloat32Array, by: int) -> PackedFloat32Array:
	var b := a.slice(by)
	b.append_array(a.slice(0, by))
	return b

static func _turn2(a: PackedVector2Array, by: int) -> PackedVector2Array:
	var b := a.slice(by)
	b.append_array(a.slice(0, by))
	return b

static func _turn3(a: PackedVector3Array, by: int) -> PackedVector3Array:
	var b := a.slice(by)
	b.append_array(a.slice(0, by))
	return b

static func _smooth(p: PackedVector3Array, r: int, with_y: bool, with_xz: bool = true, ring: bool = true) -> PackedVector3Array:
	var n := p.size()
	var out := p.duplicate()
	for i in n:
		if not ring and (i < r or i >= n - r):       # the ends of a one-way course stay where they are
			continue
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
	var over := absf(d) - float(tr.hw[i]) - 0.4
	return 1.0 if over <= 0.0 else 1.0 - smoothstep(0.0, float(tr.lim[i]) - float(tr.hw[i]) - 0.6, over)

## Height of the ground at sample s (a fraction is fine), d metres right of the middle.
static func ground(tr: Dictionary, s: float, d: float) -> float:
	var n: int = tr.n
	var g: PackedFloat32Array = tr.g          # asked thousands of times a second: everything it needs in one array
	var i := int(floor(s))
	var u := s - i
	i = posmod(i, n)
	var p := i * G_N
	var q := p + G_N if i + 1 < n else 0
	var v := 1.0 - u
	var half := g[p + 4] * v + g[q + 4] * u
	var over := absf(d) - half
	var up := g[p + 1] * v + g[q + 1] * u
	var y := g[p] * v + g[q] * u + (g[p + 3] * v + g[q + 3] * u) * d
	if g[p + 6] == 0.0 and over > 0.0:         # a stream or a lava gap goes across everything; the rest ends in the rough
		if up != 0.0 and over > 0.4:
			up *= 1.0 - smoothstep(0.4, g[p + 5] - g[p + 4] - 0.2, over)
		y += float(tr.carve) * smoothstep(0.0, 1.8, over)        # the trail is worn into the land: beside it the ground is higher
	y += up
	var b := g[p + 2] * v + g[q + 2] * u
	if b != 0.0:
		var side := d if b > 0.0 else -d
		if side > 0.0:
			var t := minf(side / (half + 0.6), 1.35)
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
	if tr.wet[i] != 0 and absf(d) < float(tr.lim[i]):
		return WATER if tr.wet[i] == 1 else LAVA
	if absf(d) > float(tr.hw[i]) + 0.6:
		return tr.side
	if tr.kind[i] != 255 and d >= tr.from[i] and d <= tr.to[i]:
		return tr.kind[i]
	return tr.main

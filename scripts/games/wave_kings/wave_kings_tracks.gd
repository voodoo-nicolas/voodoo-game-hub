extends RefCounted

## Wave Kings: the water courses, as data, and the arithmetic of the water on them.
## A course is a closed lap ("pts", drawn on a small map, x right, z down) or a river run from A to B ("path": metres,
## degrees turned, metres the river falls). build() turns it into one sample per metre; everybody (engine, sea, land,
## scenery, menus) reads that.
##
## What lies on a course, all as [where (0..1 of the way), ...]:
##   chop    [at, metres, size]            rougher (or calmer) water: the height of the swell there, metres
##   rapids  [at, metres]                  white water: short steep waves and a strong current (rivers)
##   ramps   [at, off, size]               a floating wooden ramp; off = -1..1 across the course, size = metres high
##   rocks   [at, off, radius, kind]       something solid: "rock", "post", "floe", "stump", "buoy" (soft)
##   whirls  [at, off, radius]             a whirlpool: it pulls and turns the boat
##   nitro   [at, off]                     a floating can that fills the tank
##   falls   [at, metres]                  the river drops: every boat flies (rivers only)

const STEP := 1.0
const SCALE := 1.0
const RUN_UP := 90              # metres of river behind the gate of a one-way course
const RUN_OUT := 130            # and behind its finish
const SHOAL := 2.6              # shallow water beside the course, slower; behind it the shore

const ROCK := "rock"
const POST := "post"
const FLOE := "floe"
const STUMP := "stump"
const BUOY := "buoy"

## The waves, one formula for the engine and for the shader (wave_kings_sea.gd writes it into both):
## [length m, share of the long swell, direction (degrees), phase]. The two long ones grow with the sea, the short ones
## stop growing: a storm is hills of water, not needles.
const WAVES := [[36.0, 0.70, 20.0, 0.3], [21.0, 0.40, -38.0, 1.9], [12.5, 0.52, 74.0, 4.1], [7.2, 0.28, -64.0, 2.7]]
const WAVE_G := 9.8

const THEMES := ["lake", "lagoon", "canal", "canyon", "bayou", "fjord", "ocean", "neon"]
const THEME_NAMES := {"lake": "Lake", "lagoon": "Lagoon", "canal": "Old Town", "canyon": "Canyon", "bayou": "Bayou", "fjord": "Fjord", "ocean": "Ocean", "neon": "Neon Harbor"}

const TRACKS := [
	{"id": "mirror", "name": "Mirror Lake", "theme": "lake", "laps": 3, "width": 26.0, "sea": 0.10,
		"pts": [[0, 0], [130, -8], [250, 10], [330, 80], [318, 180], [215, 215], [120, 180], [30, 228], [-90, 235], [-165, 165], [-160, 60], [-95, 5]],
		"chop": [[0.42, 90, 0.18]],
		"ramps": [[0.09, 0.0, 1.7], [0.58, -0.3, 1.7], [0.80, 0.35, 1.7]],
		"rocks": [[0.33, 0.8, 1.6, ROCK], [0.70, -0.75, 1.5, ROCK]], "nitro": [[0.22, 0.5], [0.52, -0.5], [0.90, 0.0]]},
	{"id": "pinewater", "name": "Pinewater", "theme": "lake", "laps": 3, "width": 23.0, "sea": 0.13,
		"pts": [[0, 0], [120, 0], [225, -40], [330, -20], [365, 75], [300, 150], [190, 130], [105, 165], [120, 255], [60, 320], [-50, 300], [-85, 205], [-60, 110], [-135, 60], [-110, 0]],
		"chop": [[0.30, 80, 0.24], [0.74, 70, 0.26]],
		"ramps": [[0.07, 0.3, 1.8], [0.26, -0.3, 1.9], [0.62, 0.0, 2.1]],
		"rocks": [[0.36, 0.0, 2.0, ROCK], [0.49, -0.7, 1.6, ROCK], [0.80, 0.55, 1.8, ROCK]], "nitro": [[0.18, -0.4], [0.45, 0.5], [0.70, 0.4], [0.93, -0.4]]},
	{"id": "coral", "name": "Coral Ring", "theme": "lagoon", "laps": 3, "width": 27.0, "sea": 0.17,
		"pts": [[0, 0], [115, 5], [225, -25], [325, 15], [360, 115], [290, 195], [180, 190], [85, 230], [-30, 260], [-135, 215], [-150, 110], [-95, 25]],
		"chop": [[0.36, 110, 0.32]],
		"ramps": [[0.12, -0.35, 1.8], [0.45, 0.35, 2.0], [0.66, 0.0, 1.8]],
		"rocks": [[0.25, 0.7, 1.8, ROCK], [0.56, -0.2, 2.0, ROCK], [0.83, 0.5, 1.6, ROCK]], "nitro": [[0.20, -0.5], [0.40, -0.3], [0.60, 0.5], [0.90, 0.2]]},
	{"id": "palmway", "name": "Palm Channel", "theme": "lagoon", "laps": 3, "width": 22.0, "sea": 0.15,
		"pts": [[0, 0], [130, 0], [240, 30], [250, 130], [160, 175], [180, 265], [290, 290], [330, 385], [240, 450], [120, 420], [50, 330], [30, 215], [-60, 160], [-130, 80], [-95, 5]],
		"chop": [[0.52, 120, 0.36]],
		"ramps": [[0.08, 0.0, 1.9], [0.50, 0.3, 2.2], [0.84, -0.35, 1.9]],
		"rocks": [[0.24, -0.6, 1.6, ROCK], [0.36, 0.4, 1.8, ROCK], [0.68, 0.0, 2.2, ROCK]], "whirls": [[0.60, 0.4, 5.0]], "nitro": [[0.17, 0.5], [0.42, -0.5], [0.73, 0.5], [0.94, 0.0]]},
	{"id": "oldharbor", "name": "Old Harbor", "theme": "canal", "laps": 3, "width": 20.0, "sea": 0.08,
		"pts": [[0, 0], [125, 0], [215, 0], [275, 45], [275, 130], [225, 185], [130, 190], [80, 240], [80, 320], [20, 370], [-70, 365], [-120, 310], [-120, 200], [-125, 80], [-85, 10]],
		"chop": [[0.55, 90, 0.16]],
		"ramps": [[0.10, 0.35, 1.7], [0.66, -0.3, 1.8]],
		"rocks": [[0.22, -0.55, 0.7, POST], [0.235, -0.55, 0.7, POST], [0.40, 0.6, 0.7, POST], [0.415, 0.6, 0.7, POST], [0.76, 0.0, 0.7, POST], [0.90, 0.6, 0.7, POST]], "nitro": [[0.18, 0.4], [0.35, -0.4], [0.58, 0.4], [0.86, -0.3]]},
	{"id": "bridges", "name": "Seven Bridges", "theme": "canal", "laps": 3, "width": 18.5, "sea": 0.10,
		"pts": [[0, 0], [140, 0], [255, 0], [305, 55], [290, 140], [210, 160], [170, 225], [220, 295], [320, 300], [365, 370], [310, 440], [180, 445], [60, 440], [0, 390], [-5, 280], [-70, 230], [-145, 180], [-150, 70], [-95, 5]],
		"chop": [[0.62, 80, 0.2]],
		"ramps": [[0.075, -0.3, 1.9], [0.58, 0.3, 2.0], [0.90, 0.0, 1.8]],
		"rocks": [[0.19, 0.5, 0.7, POST], [0.30, -0.5, 0.7, POST], [0.46, 0.0, 0.7, POST], [0.67, -0.55, 0.7, POST], [0.68, 0.55, 0.7, POST], [0.79, 0.0, 0.7, POST]], "nitro": [[0.14, 0.4], [0.36, 0.4], [0.62, -0.5], [0.84, 0.5]]},
	{"id": "redgorge", "name": "Red Gorge", "theme": "canyon", "laps": 1, "width": 20.0, "sea": 0.10, "high": 60.0, "current": 3.0,
		"path": [[190, 0, 1.0], [130, 62, 1.0], [140, -10, 2.0], [160, -84, 2.0], [170, 8, 2.0], [120, 58, 1.0], [130, 44, 1.5], [200, -8, 2.5], [150, -78, 1.5], [150, -36, 1.5], [200, 4, 2.0], [140, 82, 1.0], [170, 6, 1.5], [150, -62, 1.5], [220, 0, 1.0]],
		"rapids": [[0.15, 100], [0.46, 130], [0.72, 110]], "falls": [[0.30, 2.6], [0.62, 3.4]],
		"ramps": [[0.09, 0.0, 1.9], [0.52, 0.3, 2.1], [0.87, -0.2, 2.1]],
		"rocks": [[0.17, 0.35, 1.8, ROCK], [0.21, -0.5, 1.6, ROCK], [0.38, 0.0, 2.2, ROCK], [0.475, -0.35, 1.8, ROCK], [0.50, 0.6, 1.6, ROCK], [0.735, 0.2, 2.0, ROCK], [0.80, -0.6, 1.8, ROCK]], "nitro": [[0.12, 0.4], [0.25, -0.4], [0.42, 0.4], [0.57, -0.4], [0.70, 0.5], [0.83, 0.3]]},
	{"id": "rattle", "name": "Rattlesnake Run", "theme": "canyon", "laps": 1, "width": 17.5, "sea": 0.12, "high": 80.0, "current": 4.0,
		"path": [[180, 0, 1.5], [120, -58, 1.5], [110, 74, 1.5], [150, 14, 2.0], [140, -88, 2.0], [130, -24, 2.0], [150, 86, 2.5], [180, 6, 2.5], [110, 52, 1.5], [150, -76, 2.0], [130, -46, 2.0], [190, 10, 2.5], [140, 88, 2.0], [140, 24, 2.0], [170, -82, 2.0], [120, -20, 1.5], [230, 8, 1.5]],
		"rapids": [[0.12, 110], [0.33, 120], [0.55, 140], [0.80, 120]], "falls": [[0.24, 3.0], [0.47, 4.0], [0.70, 3.0]],
		"ramps": [[0.07, 0.3, 2.0], [0.40, -0.3, 2.2], [0.90, 0.0, 2.3]],
		"rocks": [[0.14, -0.4, 1.7, ROCK], [0.18, 0.5, 1.7, ROCK], [0.30, 0.0, 2.0, ROCK], [0.35, 0.5, 1.7, ROCK], [0.52, -0.4, 1.8, ROCK], [0.58, 0.3, 1.8, ROCK], [0.64, -0.5, 1.7, ROCK], [0.76, 0.1, 2.0, ROCK], [0.83, -0.5, 1.7, ROCK]], "whirls": [[0.62, 0.4, 4.5]], "nitro": [[0.10, -0.5], [0.21, 0.0], [0.37, -0.4], [0.50, 0.5], [0.67, 0.4], [0.86, 0.5]]},
	{"id": "gator", "name": "Gator Bend", "theme": "bayou", "laps": 3, "width": 21.0, "sea": 0.05,
		"pts": [[0, 0], [120, 5], [210, -35], [310, -20], [340, 70], [270, 130], [285, 215], [220, 285], [115, 265], [55, 195], [-30, 190], [-85, 260], [-180, 240], [-200, 145], [-145, 65], [-80, 5]],
		"chop": [[0.40, 70, 0.14]],
		"ramps": [[0.08, 0.3, 1.7], [0.48, 0.0, 1.9], [0.88, -0.3, 1.8]],
		"rocks": [[0.17, -0.5, 1.1, STUMP], [0.29, 0.55, 1.1, STUMP], [0.37, -0.3, 1.2, STUMP], [0.60, 0.5, 1.1, STUMP], [0.68, -0.5, 1.2, STUMP], [0.80, 0.2, 1.1, STUMP]], "nitro": [[0.14, 0.4], [0.33, -0.5], [0.55, -0.4], [0.76, -0.4]]},
	{"id": "mangrove", "name": "Mangrove Maze", "theme": "bayou", "laps": 3, "width": 17.5, "sea": 0.06,
		"pts": [[0, 0], [115, 0], [180, 50], [165, 130], [215, 190], [315, 180], [375, 240], [345, 325], [245, 335], [170, 290], [90, 330], [85, 415], [0, 455], [-85, 410], [-80, 315], [-20, 250], [-55, 180], [-145, 150], [-155, 60], [-90, 5]],
		"chop": [[0.42, 60, 0.12]],
		"ramps": [[0.065, 0.0, 1.8], [0.33, 0.3, 1.9], [0.71, -0.2, 2.0]],
		"rocks": [[0.16, 0.45, 1.1, STUMP], [0.24, -0.4, 1.1, STUMP], [0.39, 0.5, 1.2, STUMP], [0.46, -0.4, 1.1, STUMP], [0.54, 0.3, 1.1, STUMP], [0.64, -0.5, 1.1, STUMP], [0.78, 0.4, 1.2, STUMP], [0.88, -0.4, 1.1, STUMP]], "whirls": [[0.59, -0.5, 4.0]], "nitro": [[0.13, -0.4], [0.29, 0.4], [0.50, 0.4], [0.68, 0.5], [0.93, 0.3]]},
	{"id": "glaciergate", "name": "Glacier Gate", "theme": "fjord", "laps": 3, "width": 25.0, "sea": 0.24,
		"pts": [[0, 0], [130, -5], [250, 15], [355, -15], [430, 60], [400, 160], [290, 180], [220, 250], [110, 270], [35, 200], [-60, 190], [-150, 225], [-215, 145], [-170, 45], [-90, 5]],
		"chop": [[0.12, 120, 0.36], [0.62, 110, 0.34]],
		"ramps": [[0.09, -0.35, 2.0], [0.41, 0.3, 2.1], [0.82, 0.0, 2.1]],
		"rocks": [[0.20, 0.3, 2.4, FLOE], [0.29, -0.5, 2.0, FLOE], [0.47, 0.0, 2.6, FLOE], [0.55, 0.6, 2.0, FLOE], [0.72, -0.4, 2.4, FLOE], [0.90, 0.5, 2.0, FLOE]], "nitro": [[0.16, -0.5], [0.36, 0.5], [0.60, -0.4], [0.78, 0.5]]},
	{"id": "icebreaker", "name": "Icebreaker", "theme": "fjord", "laps": 1, "width": 20.0, "sea": 0.20, "high": 40.0, "current": 2.0,
		"path": [[200, 0, 0.5], [160, -56, 1.0], [170, 40, 1.0], [150, 72, 1.0], [180, -8, 1.0], [170, -86, 1.0], [150, 30, 1.0], [160, 78, 1.0], [210, 0, 1.0], [160, -70, 1.0], [150, -38, 1.0], [200, 10, 1.0], [160, 80, 1.0], [240, 0, 0.5]],
		"rapids": [[0.34, 100], [0.66, 120]], "falls": [[0.27, 3.0], [0.58, 4.2]],
		"chop": [[0.80, 160, 0.36]],
		"ramps": [[0.10, 0.0, 2.1], [0.45, -0.3, 2.2], [0.76, 0.3, 2.3]],
		"rocks": [[0.14, 0.4, 2.3, FLOE], [0.19, -0.4, 2.0, FLOE], [0.23, 0.2, 2.0, FLOE], [0.37, -0.5, 2.0, ROCK], [0.41, 0.4, 2.2, FLOE], [0.50, 0.0, 2.4, FLOE], [0.64, 0.5, 2.0, ROCK], [0.71, -0.4, 2.2, FLOE], [0.85, 0.0, 2.5, FLOE], [0.91, -0.6, 2.0, FLOE]], "nitro": [[0.12, -0.5], [0.32, 0.0], [0.48, 0.5], [0.62, -0.4], [0.80, -0.4], [0.88, 0.5]]},
	{"id": "capethunder", "name": "Cape Thunder", "theme": "ocean", "laps": 3, "width": 30.0, "sea": 0.62,
		"pts": [[0, 0], [140, -10], [275, 20], [395, 5], [470, 95], [425, 210], [300, 235], [200, 310], [70, 330], [-60, 290], [-170, 235], [-205, 115], [-130, 20]],
		"chop": [[0.18, 160, 0.85], [0.56, 130, 0.78]],
		"ramps": [[0.44, 0.3, 2.1], [0.78, -0.3, 2.2]],
		"rocks": [[0.33, -0.6, 2.6, ROCK], [0.50, 0.55, 2.4, ROCK], [0.70, 0.0, 2.8, ROCK]], "nitro": [[0.14, 0.5], [0.30, 0.3], [0.62, -0.5], [0.90, 0.3]]},
	{"id": "oilrig", "name": "The Rig", "theme": "ocean", "laps": 3, "width": 26.0, "sea": 0.72,
		"pts": [[0, 0], [130, 0], [245, 35], [260, 145], [350, 200], [455, 175], [530, 255], [490, 365], [370, 400], [255, 350], [160, 400], [40, 410], [-50, 330], [-45, 215], [-130, 145], [-150, 45], [-85, 0]],
		"chop": [[0.24, 120, 0.95], [0.66, 160, 0.98]],
		"ramps": [[0.09, -0.3, 2.2], [0.52, 0.3, 2.3]],
		"rocks": [[0.31, 0.5, 1.6, POST], [0.40, -0.4, 1.6, POST], [0.58, 0.0, 1.6, POST], [0.75, 0.5, 2.4, ROCK], [0.86, -0.5, 2.4, ROCK]], "whirls": [[0.46, -0.35, 6.0]], "nitro": [[0.17, 0.4], [0.36, 0.0], [0.62, 0.5], [0.81, 0.3], [0.94, -0.4]]},
	{"id": "neondocks", "name": "Neon Docks", "theme": "neon", "laps": 3, "width": 21.0, "sea": 0.14,
		"pts": [[0, 0], [135, 0], [260, 0], [350, 25], [380, 115], [320, 180], [215, 180], [160, 235], [195, 325], [140, 395], [30, 395], [-60, 355], [-80, 250], [-150, 180], [-165, 75], [-100, 5]],
		"chop": [[0.28, 90, 0.28], [0.72, 90, 0.26]],
		"ramps": [[0.08, 0.3, 2.0], [0.37, -0.3, 2.1], [0.60, 0.3, 2.1], [0.90, 0.0, 2.0]],
		"rocks": [[0.17, -0.5, 0.8, POST], [0.24, 0.5, 0.8, POST], [0.46, 0.0, 0.8, POST], [0.67, -0.5, 0.8, POST], [0.79, 0.45, 0.8, POST]], "nitro": [[0.14, 0.5], [0.33, 0.4], [0.54, -0.4], [0.75, -0.3], [0.95, 0.4]]},
	{"id": "midnight", "name": "Midnight Mile", "theme": "neon", "laps": 3, "width": 19.0, "sea": 0.18,
		"pts": [[0, 0], [150, 0], [285, -10], [375, 45], [360, 140], [270, 170], [255, 250], [330, 310], [440, 300], [505, 375], [455, 460], [330, 470], [205, 455], [120, 395], [130, 290], [60, 225], [-50, 235], [-130, 180], [-150, 80], [-95, 5]],
		"chop": [[0.17, 100, 0.34], [0.56, 120, 0.38]],
		"ramps": [[0.065, -0.3, 2.1], [0.31, 0.3, 2.1], [0.51, 0.0, 2.3], [0.86, -0.3, 2.2]],
		"rocks": [[0.15, 0.4, 0.8, POST], [0.22, -0.5, 0.8, POST], [0.36, 0.0, 0.8, POST], [0.46, 0.5, 0.8, POST], [0.62, -0.5, 0.8, POST], [0.70, 0.4, 0.8, POST], [0.79, 0.0, 0.8, POST]], "whirls": [[0.41, -0.4, 4.5]], "nitro": [[0.12, 0.5], [0.28, -0.4], [0.49, 0.5], [0.66, 0.5], [0.92, 0.4]]},
	{"id": "school", "name": "Training Bay", "theme": "lagoon", "laps": 1, "width": 27.0, "sea": 0.10, "school": true,
		"pts": [[0, 0], [120, 0], [240, 0], [330, 50], [325, 145], [230, 185], [110, 185], [-10, 185], [-125, 165], [-150, 75], [-90, 5]],
		"chop": [[0.46, 90, 0.34]],
		"ramps": [[0.24, 0.0, 1.8], [0.74, 0.0, 2.2]],
		"rocks": [], "nitro": [[0.15, 0.0], [0.62, 0.0], [0.90, 0.0]]},
]

const SCHOOL := 16
const GEO := 1                    # raise it when a course changes: saved races and ghosts of the old shape no longer count

const CUPS := [
	{"id": "lakeside", "name": "Lakeside Cup", "tracks": [0, 2, 1], "top": 27.0, "skill": 0.86, "col": Color("5fc27a")},
	{"id": "harbor", "name": "Harbor Cup", "tracks": [4, 8, 3], "top": 29.0, "skill": 0.90, "col": Color("ff9a3d")},
	{"id": "rapids", "name": "Rapids Cup", "tracks": [6, 9, 10], "top": 31.0, "skill": 0.93, "col": Color("e8553a")},
	{"id": "storm", "name": "Storm Cup", "tracks": [12, 5, 11], "top": 32.5, "skill": 0.96, "col": Color("5a86c8")},
	{"id": "night", "name": "Night Cup", "tracks": [14, 7, 13], "top": 34.0, "skill": 0.98, "col": Color("c45aff")},
	{"id": "kings", "name": "Kings Cup", "tracks": [15, 12, 7, 13], "top": 35.0, "skill": 1.0, "mirror": true, "col": Color("ffd23f")},
]
const RISE := [0.45, 0.01]        # m/s of top speed and driver skill a cup gains per race

## Practice: a lap this quick (seconds, Normal speed) is worth gold; silver and bronze leave a little more time.
## Measured with the computer's best driver, alone (tools/test_wave_kings.gd -- --tracks=a-b --laps): its best lap plus 2%.
const GOLD := {"mirror": 41.8, "pinewater": 50.7, "coral": 43.1, "palmway": 53.6, "oldharbor": 43.4, "bridges": 60.5, "redgorge": 73.0, "rattle": 74.7, "gator": 49.9,
	"mangrove": 59.8, "glaciergate": 53.1, "icebreaker": 77.9, "capethunder": 58.3, "oilrig": 67.6, "neondocks": 53.5, "midnight": 70.1, "school": 38.2}
const MEDAL_SPAN := [1.0, 1.07, 1.18]

## The cup that opens this one (-1: open from the start).
static func key_cup(i: int) -> int:
	return i - 1

static func cup_index(id: String) -> int:
	for i in CUPS.size():
		if str(CUPS[i].id) == id:
			return i
	return 0

static func one_way(ti: int) -> bool:
	return TRACKS[ti].has("path")

static func metres(ti: int) -> int:
	var m := 0.0
	for p in TRACKS[ti].get("path", []):
		m += float(p[0])
	return int(m)

static func count() -> int:
	return TRACKS.size()

## How many can be raced (the training bay is only for practice).
static func races() -> int:
	return TRACKS.size() - 1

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
	return {"track": ti, "mirror": bool(c.get("mirror", false)), "laps": int(TRACKS[ti].laps),
		"top": float(c.top) + race * float(RISE[0]), "skill": float(c.skill) + race * float(RISE[1])}

# ---------- building ----------

static func _cr(a: float, b: float, c: float, d: float, t: float) -> float:
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)

static func _ix(i: int, n: int, ring: bool) -> int:
	return posmod(i, n) if ring else clampi(i, 0, n - 1)

static func _ring_line(src: Dictionary, flip: float) -> Array:
	var p: Array = src.pts
	var np := p.size()
	var fine := PackedVector2Array()
	for i in np:
		var q0: Array = p[(i - 1 + np) % np]
		var q1: Array = p[i]
		var q2: Array = p[(i + 1) % np]
		var q3: Array = p[(i + 2) % np]
		for k in 40:
			var t := k / 40.0
			fine.append(Vector2(_cr(q0[0], q1[0], q2[0], q3[0], t), _cr(q0[1], q1[1], q2[1], q3[1], t) * flip) * SCALE)
	var length := 0.0
	var nf := fine.size()
	for i in nf:
		length += fine[i].distance_to(fine[(i + 1) % nf])
	var n := int(round(length / STEP))
	var gap := length / n
	var pos := PackedVector3Array()
	var i0 := 0
	var walked := 0.0
	var seg := fine[0].distance_to(fine[1])
	for s in n:
		var want := s * gap
		while walked + seg < want and i0 < nf - 1:
			walked += seg
			i0 += 1
			seg = fine[i0].distance_to(fine[(i0 + 1) % nf])
		var q := fine[i0].lerp(fine[(i0 + 1) % nf], clampf((want - walked) / maxf(seg, 0.001), 0.0, 1.0))
		pos.append(Vector3(q.x, 0.0, q.y))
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
			# eased in and out: a river has no corners
			a += deg_to_rad(float(q[1])) * flip * (1.0 - cos(TAU * (k + 0.5) / m)) / m
			at_ += Vector2.from_angle(a)
			y -= float(q[2]) / m
			pos.append(Vector3(at_.x, y, at_.y))
	for i in RUN_OUT:
		at_ += Vector2.from_angle(a)
		pos.append(Vector3(at_.x, y, at_.y))
	return [pos, 1.0]

## The values the engine asks for thousands of times a second, side by side: level, amp, hw, lim, white, along, (free) x2.
const G_N := 8

static func build(index: int, mirror: bool = false) -> Dictionary:
	var src: Dictionary = TRACKS[index]
	var ring: bool = not src.has("path")
	var flip := -1.0 if mirror else 1.0
	var got: Array = _ring_line(src, flip) if ring else _path_line(src, flip)
	var pos: PackedVector3Array = got[0]
	var gap: float = got[1]
	var n := pos.size()
	var up := 0 if ring else RUN_UP
	var course := n if ring else n - RUN_UP - RUN_OUT - 6
	for pass_i in 5:
		pos = _smooth(pos, 4, ring)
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
	var level := PackedFloat32Array()       # the water lying still
	for v in pos:
		level.append(v.y)
	# ---- how wide: it breathes; at the gate there is room for six abreast
	var half: float = float(src.width) / 2.0
	var hw := PackedFloat32Array()
	var lim := PackedFloat32Array()
	var walls: bool = src.theme in ["canal", "neon"]
	for i in n:
		var m := float(i - up)
		var share := m / n * TAU
		var k := 0.10 * (sin(share * roundf(n / 170.0) + index) + 0.6 * sin(share * roundf(n / 71.0) + index * 2.0)) / 1.6 if ring else 0.13 * (sin(m * 0.037 + index) + 0.6 * sin(m * 0.093 + index * 2.0)) / 1.6
		var from_gate := absf(m) if not ring else minf(m, n - m)
		var w := half * (1.0 + (k if not walls else k * 0.5))
		w = lerpf(maxf(w, 11.0), w, smoothstep(24.0, 90.0, from_gate))
		hw.append(w)
		lim.append(w + (SHOAL if not walls else 0.5))
	# ---- the sea: how high the swell runs, and where the water is white
	var amp := PackedFloat32Array()
	amp.resize(n)
	amp.fill(float(src.sea))
	var white := PackedFloat32Array()
	white.resize(n)
	var along := PackedFloat32Array()       # metres a second the river carries everything along
	along.resize(n)
	along.fill(float(src.get("current", 0.0)))
	var base_sea := float(src.sea)
	for c in src.get("chop", []):
		_patch(amp, n, up, course, ring, c, float(c[2]), 34.0)
	for c in src.get("rapids", []):
		_patch(amp, n, up, course, ring, c, 0.42, 22.0)
		_patch(white, n, up, course, ring, c, 1.0, 16.0)
		_patch(along, n, up, course, ring, c, float(src.get("current", 0.0)) + 3.5, 26.0)
	for i in n:                              # calm at the start: nobody bobs about on the grid
		var m := absf(float(i - up)) if not ring else minf(i, n - i)
		amp[i] = lerpf(minf(amp[i], 0.12), amp[i], smoothstep(20.0, 80.0, m))
	# ---- waterfalls: the river goes on `size` metres lower
	var falls: Array = []
	for f in src.get("falls", []):
		var i := up + int(float(f[0]) * course)
		var best := i
		for off in range(-40, 41, 4):        # over the edge straight ahead, not in a bend
			if absf(curv[clampi(i + off, 0, n - 1)]) + absf(curv[clampi(i + off + 25, 0, n - 1)]) < absf(curv[best]) + absf(curv[clampi(best + 25, 0, n - 1)]):
				best = i + off
		i = best
		for j in range(i, n):
			level[j] -= float(f[1]) * clampf(float(j - i) / 2.0, 0.0, 1.0)
		for k in range(-26, 34):             # smooth and fast before it, boiling below
			var j := i + k
			white[j] = maxf(white[j], 1.0 - smoothstep(3.0, 34.0, k) if k >= 0 else 0.0)
			amp[j] = lerpf(amp[j], 0.05 if k < 0 else 0.26, 1.0 - smoothstep(10.0, 30.0, absf(k)))
			along[j] = maxf(along[j], float(src.get("current", 0.0)) + 3.0 * (1.0 - smoothstep(0.0, 30.0, absf(k))))
		falls.append({"i": i, "h": float(f[1])})
	# ---- what floats and stands in the way
	var taken: Array = []                    # [from, to] samples nobody else may use
	for f in falls:
		taken.append([int(f.i) - 45, int(f.i) + 70])
	var ramps: Array = []
	for r in src.get("ramps", []):
		var want := up + int(float(r[0]) * course)
		var best := -1
		var least := INF
		for off in range(-60, 61, 4):         # on the straightest water near where it was asked for
			var i := want + off
			if (not ring and (i < up + 60 or i > up + course - 110)) or _is_taken(taken, i, 26, n, ring):
				continue
			var bend := 0.0
			for k in range(-14, 62, 3):
				bend += absf(curv[_ix(i + k, n, ring)]) * 3.0
			bend += absf(off) * 0.002
			if bend < least:
				least = bend
				best = i
		if best < 0:
			continue
		var j := _ix(best, n, ring)
		var size := float(r[2])
		var wide := 3.1
		var room := maxf(hw[j] - wide - 0.6, 0.0)
		ramps.append({"i": j, "d": clampf(float(r[1]) * flip * hw[j] * 0.8, -room, room), "h": size, "len": RAMP_L, "w": wide, "bend": least})
		taken.append([best - 14, best + 62])
	var rocks: Array = []
	for r in src.get("rocks", []):
		var want := up + int(float(r[0]) * course)
		for off in range(0, 90, 5):
			var i := want + off
			if _is_taken(taken, i, 5, n, ring):
				continue
			var j := _ix(i, n, ring)
			var rad := float(r[2])
			rocks.append({"i": j, "d": clampf(float(r[1]) * flip, -1.0, 1.0) * (hw[j] - rad * 0.4), "r": rad, "kind": str(r[3])})
			break
	var whirls: Array = []
	for r in src.get("whirls", []):
		var i := up + int(float(r[0]) * course)
		if not _is_taken(taken, i, 8, n, ring):
			var j := _ix(i, n, ring)
			whirls.append({"i": j, "d": float(r[1]) * flip * hw[j], "r": float(r[2])})
	var nitro: Array = []
	for r in src.get("nitro", []):
		var j := _ix(up + int(float(r[0]) * course), n, ring)
		nitro.append({"i": j, "d": float(r[1]) * flip * (hw[j] - 2.0)})
	# ---- checkpoints
	var checks: Array = []
	for q in ([0.25, 0.5, 0.75] if ring else [0.17, 0.33, 0.5, 0.67, 0.83]):
		var j := up + int(q * course)
		while _is_taken(taken, j, 2, n, ring):
			j += 2
		checks.append(j % n)
	if not ring:                             # turn everything so that the gate is sample 0
		pos = _turn3(pos, up)
		dir = _turn2(dir, up)
		right = _turn2(right, up)
		level = _turn1(level, up)
		curv = _turn1(curv, up)
		amp = _turn1(amp, up)
		white = _turn1(white, up)
		along = _turn1(along, up)
		hw = _turn1(hw, up)
		lim = _turn1(lim, up)
		for list in [ramps, rocks, whirls, nitro, falls]:
			for f in list:
				f.i = posmod(int(f.i) - up, n)
		for k in checks.size():
			checks[k] = posmod(int(checks[k]) - up, n)
	for i in n:
		pos[i].y = level[i]
	for list in [ramps, rocks, whirls, nitro]:      # where they lie on the map
		for f in list:
			var p: Vector3 = pos[f.i]
			var r: Vector2 = right[f.i]
			f["pos"] = Vector2(p.x + r.x * float(f.d), p.z + r.y * float(f.d))
			f["dir"] = dir[f.i]
			f["y"] = p.y
	var g := PackedFloat32Array()
	g.resize(n * G_N)
	for i in n:
		g[i * G_N] = level[i]
		g[i * G_N + 1] = amp[i]
		g[i * G_N + 2] = hw[i]
		g[i * G_N + 3] = lim[i]
		g[i * G_N + 4] = white[i]
		g[i * G_N + 5] = along[i]
	return {"g": g, "index": index, "id": src.id, "name": src.name, "theme": src.theme, "mirror": mirror, "width": float(src.width), "half": half, "limit": half + SHOAL,
		"hw": hw, "lim": lim, "tight": float(src.width) < 19.5, "walls": walls, "way": not ring, "fin": n if ring else course, "end": n if ring else course + RUN_OUT + 6, "laps": int(src.laps),
		"n": n, "step": gap, "length": course * gap, "pos": pos, "level": level, "dir": dir, "right": right, "curv": curv, "amp": amp, "white": white, "along": along, "sea": base_sea,
		"ramps": ramps, "rocks": rocks, "whirls": whirls, "nitro": nitro, "falls": falls, "checks": checks, "school": bool(src.get("school", false))}

## Eases `list` to `to` over a stretch [at, metres].
static func _patch(list: PackedFloat32Array, n: int, up: int, course: int, ring: bool, c: Array, to: float, soft: float) -> void:
	var i0 := up + int(float(c[0]) * course)
	var m := float(c[1])
	for k in range(-int(soft), int(m + soft)):
		var u := smoothstep(-soft, 0.0, k) * (1.0 - smoothstep(m, m + soft, k))
		var j := _ix(i0 + k, n, ring)
		list[j] = lerpf(list[j], to, u)

static func _is_taken(taken: Array, i: int, by: int, n: int, ring: bool) -> bool:
	for t in taken:
		var a := int(t[0]) - by
		var span := int(t[1]) - int(t[0]) + by * 2
		if (posmod(i - a, n) if ring else i - a) in range(0, span + 1):
			return true
	return false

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

static func _smooth(p: PackedVector3Array, r: int, ring: bool) -> PackedVector3Array:
	var n := p.size()
	var out := p.duplicate()
	for i in n:
		if not ring and (i < r or i >= n - r):
			continue
		out[i] = (p[(i - r + n) % n] + p[i] * 2.0 + p[(i + r) % n]) / 4.0
	return out

# ---------- what the hulls ask ----------

const RAMP_L := 13.0             # metres from the water to the lip of a ramp

## How high a ramp stands `u` metres up it: gentle at the foot, steeper at the lip.
static func ramp_h(size: float, u: float) -> float:
	var t := clampf(u / RAMP_L, 0.0, 1.0)
	return size * (0.55 * t + 0.45 * t * t)

## One of the packed values at sample s (a fraction is fine): 0 level, 1 swell, 2 half width, 3 limit, 4 white, 5 current.
static func val(tr: Dictionary, s: float, which: int) -> float:
	var g: PackedFloat32Array = tr.g
	var n: int = tr.n
	var i := int(floor(s))
	var u := s - i
	i = posmod(i, n)
	var j := i + 1 if i + 1 < n else 0
	return lerpf(g[i * G_N + which], g[j * G_N + which], u)

## A point on the still water there.
static func at(tr: Dictionary, s: float, d: float) -> Vector3:
	var n: int = tr.n
	var i := int(floor(s))
	var u := s - i
	i = posmod(i, n)
	var j := i + 1 if i + 1 < n else 0
	var p: Vector3 = (tr.pos[i] as Vector3).lerp(tr.pos[j], u)
	var r: Vector2 = (tr.right[i] as Vector2).lerp(tr.right[j], u)
	return Vector3(p.x + r.x * d, val(tr, s, 0), p.z + r.y * d)

## How far a wave of that length has run and how much of it there is: height of the water over its level at (x, z), time t,
## where the swell is `amp`. The shader says the same (wave_kings_sea.gd WAVE_CODE).
static func wave(x: float, z: float, t: float, amp: float) -> float:
	var chop := amp / (1.0 + 2.2 * amp)
	var y := 0.0
	for k in 4:
		var q := WAVE_K[k]
		y += q.w * (amp if k < 2 else chop) * sin(q.x * x + q.y * z - q.z * t + float(WAVES[k][3]))
	return y

## The same waves as numbers: (kx, kz, speed, share).
static var WAVE_K: Array[Vector4] = _wave_k()

static func _wave_k() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for w in WAVES:
		var k := TAU / float(w[0])
		var a := deg_to_rad(float(w[2]))
		out.append(Vector4(cos(a) * k, sin(a) * k, sqrt(WAVE_G * k), float(w[1])))
	return out

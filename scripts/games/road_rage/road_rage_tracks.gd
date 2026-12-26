extends RefCounted

## Road Rage: the tracks as DATA (14 short, 6 long), and the builder that turns a track's control points into an
## evenly spaced centre line (one sample every STEP metres) the race engine and the 3D world share.
##
## A track: "pts" = closed loop of [x, z, height]; "width" of the road; "edge" = what waits past the
## road ("grass": a slow shoulder then a barrier, "wall": a barrier right at the edge, "fall": nothing,
## you drop and are put back); "grip" (1 = tarmac, lower = ice); "boosts" = boost pads as
## [lap fraction, sideways offset in road widths]; "boxes" = item box rows as lap fractions;
## "mud" = slow patches as [lap fraction, sideways offset in road widths, radius].
## Names are shown through tr() by the game (tools/i18n/es.json).
## Tracks 6-13 (round 3): one per region, drawn by formula (a circle bent by a few waves, or a rounded
## rectangle) and pasted here as points. The last, "viral", is the bonus lap: eight stretches, each a
## nod to another game of the hub (road_rage_themes.gd SECTORS). The id "canyon" keeps its name in
## saves; the track is Oasis Bazaar since round 3 (Arabic look).

const STEP := 2.0
const SCALE := 1.5       # the control points below are drawn small; the road is this much bigger
const SHOULDER := 7.0   # the slow strip between the road and the barrier ("grass" edges)

const TRACKS := [
	{"id": "speedway", "name": "Sunset Speedway", "theme": "meadow", "width": 15.0, "edge": "grass", "grip": 1.0, "laps": 3,
		"pts": [[0, 0, 0], [60, 0, 0], [110, 10, 0], [130, 45, 1], [110, 85, 2], [70, 95, 2], [40, 84, 1], [10, 95, 1], [-40, 90, 0], [-65, 55, 0], [-50, 15, 0]],
		"boosts": [[0.08, 0.0], [0.47, -0.2], [0.78, 0.2]],
		"boxes": [0.16, 0.42, 0.68, 0.9],
		"mud": []},
	{"id": "canyon", "name": "Oasis Bazaar", "theme": "desert", "width": 16.0, "edge": "grass", "grip": 0.95, "laps": 3,
		"pts": [[0, 0, 0], [70, -10, 0], [130, 20, 2], [150, 70, 5], [110, 110, 7], [60, 90, 5], [30, 130, 3], [-30, 140, 1], [-80, 110, 0], [-78, 62, 2], [-102, 26, 3], [-62, -16, 1]],
		"boosts": [[0.05, 0.0], [0.36, 0.25], [0.6, -0.25], [0.86, 0.0]],
		"boxes": [0.13, 0.3, 0.52, 0.74, 0.93],
		"mud": [[0.22, 0.25, 4.0], [0.44, -0.2, 4.5], [0.66, 0.2, 4.0], [0.8, -0.25, 4.0]]},
	{"id": "frost", "name": "Frostbite Pass", "theme": "snow", "width": 15.0, "edge": "grass", "grip": 0.55, "laps": 3,
		"pts": [[0, 0, 0], [50, 0, 0], [90, -30, 3], [140, -20, 6], [160, 30, 9], [120, 60, 7], [130, 110, 4], [80, 130, 2], [40, 100, 4], [0, 122, 6], [-48, 98, 4], [-62, 48, 2], [-42, 6, 0]],
		"boosts": [[0.1, 0.0], [0.5, 0.0], [0.82, 0.2]],
		"boxes": [0.2, 0.4, 0.62, 0.88],
		"mud": [[0.3, -0.2, 3.5], [0.7, 0.25, 3.5]]},
	{"id": "overpass", "name": "Neon Overpass", "theme": "city", "width": 14.0, "edge": "wall", "grip": 1.0, "laps": 3,
		"pts": [[-80, -38, 0], [-40, -30, 0], [0, 0, 0], [40, 30, 0], [80, 38, 0], [112, 0, 0], [80, -38, 0], [40, -30, 4], [0, 0, 8], [-40, 30, 4], [-80, 38, 0], [-112, 0, 0]],
		"boosts": [[0.03, 0.0], [0.3, 0.0], [0.55, 0.0], [0.8, 0.0]],
		"boxes": [0.1, 0.36, 0.6, 0.86],
		"mud": []},
	{"id": "magma", "name": "Magma Keep", "theme": "lava", "width": 13.0, "edge": "fall", "grip": 1.0, "laps": 3,
		"pts": [[0, 0, 4], [50, -15, 4], [90, 10, 6], [80, 55, 9], [40, 50, 11], [18, 85, 9], [52, 112, 6], [20, 140, 4], [-30, 120, 6], [-30, 75, 9], [-70, 60, 7], [-80, 15, 5], [-40, -10, 4]],
		"boosts": [[0.06, 0.0], [0.5, 0.0], [0.9, 0.0]],
		"boxes": [0.14, 0.34, 0.58, 0.8],
		"mud": []},
	{"id": "stratos", "name": "Stratos Loop", "theme": "sky", "width": 17.0, "edge": "fall", "grip": 0.9, "laps": 3,
		"pts": [[0, 0, 20], [80, 0, 20], [140, 30, 26], [150, 90, 34], [100, 130, 30], [40, 110, 22], [0, 140, 16], [-60, 130, 12], [-100, 80, 16], [-90, 20, 22], [-50, -10, 20]],
		"boosts": [[0.04, 0.0], [0.2, 0.25], [0.38, -0.25], [0.55, 0.0], [0.72, 0.25], [0.9, -0.25]],
		"boxes": [0.12, 0.3, 0.48, 0.66, 0.84],
		"mud": []},
	{"id": "tropical", "name": "Coconut Cays", "theme": "tropical", "width": 16.0, "edge": "fall", "grip": 0.95, "laps": 3,
		"pts": [[143, 0, 2.5], [102, 28, 3.1], [75, 47, 3.5], [49, 63, 3.4], [13, 56, 2.8], [-13, 54, 2.2], [-55, 71, 1.6], [-103, 64, 1.5], [-119, 32, 1.9], [-128, 0, 2.5], [-126, -34, 3.1], [-80, -50, 3.5], [-35, -45, 3.4], [-14, -58, 2.8], [17, -72, 2.2], [49, -63, 1.6], [87, -54, 1.5], [137, -37, 1.9]],
		"boosts": [[0.05, 0.0], [0.4, 0.2], [0.72, -0.2]],
		"boxes": [0.14, 0.34, 0.56, 0.8],
		"mud": []},
	{"id": "japan", "name": "Sakura Circuit", "theme": "japan", "width": 15.0, "edge": "grass", "grip": 1.0, "laps": 3,
		"pts": [[106, 31, 4.6], [65, 54, 5.0], [29, 60, 4.9], [1, 81, 4.4], [-44, 97, 3.6], [-82, 72, 2.6], [-81, 26, 1.6], [-69, -6, 0.7], [-74, -39, 0.2], [-66, -84, 0.0], [-25, -104, 0.3], [17, -80, 0.9], [40, -54, 1.9], [73, -41, 2.9], [110, -13, 3.9]],
		"boosts": [[0.06, 0.0], [0.45, -0.2], [0.8, 0.2]],
		"boxes": [0.15, 0.38, 0.62, 0.88],
		"mud": [[0.28, 0.2, 3.5], [0.7, -0.2, 3.5]]},
	{"id": "mountain", "name": "Eagle Ridge", "theme": "mountain", "width": 15.0, "edge": "grass", "grip": 0.95, "laps": 3,
		"pts": [[129, 11, 1.0], [88, 41, 6.9], [49, 53, 11.1], [28, 82, 13.5], [-12, 102, 17.4], [-49, 80, 24.2], [-75, 54, 30.9], [-116, 30, 32.8], [-129, -11, 29.0], [-88, -41, 23.1], [-49, -53, 18.9], [-28, -82, 16.5], [12, -102, 12.6], [49, -80, 5.8], [75, -54, -0.9], [116, -30, -2.8]],
		"boosts": [[0.04, 0.0], [0.3, 0.2], [0.58, -0.2], [0.85, 0.0]],
		"boxes": [0.12, 0.36, 0.6, 0.84],
		"mud": [[0.2, -0.2, 3.5], [0.5, 0.25, 3.5], [0.75, -0.2, 3.5]]},
	{"id": "newyork", "name": "Skyline Dash", "theme": "newyork", "width": 14.0, "edge": "wall", "grip": 1.0, "laps": 3,
		"pts": [[125, 0, 10.0], [120, 42, 12.8], [103, 59, 14.0], [73, 69, 12.8], [0, 72, 10.0], [-73, 69, 7.2], [-103, 59, 6.0], [-120, 42, 7.2], [-125, 0, 10.0], [-120, -42, 12.8], [-103, -59, 14.0], [-73, -69, 12.8], [0, -72, 10.0], [73, -69, 7.2], [103, -59, 6.0], [120, -42, 7.2]],
		"boosts": [[0.04, 0.0], [0.29, 0.0], [0.54, 0.0], [0.79, 0.0]],
		"boxes": [0.12, 0.37, 0.62, 0.87],
		"mud": []},
	{"id": "rome", "name": "Circus Maximus", "theme": "rome", "width": 18.0, "edge": "grass", "grip": 1.0, "laps": 4,
		"pts": [[128, 0, 0], [118, 29, 0], [89, 46, 0], [40, 55, 0], [-40, 55, 0], [-89, 46, 0], [-118, 29, 0], [-128, 0, 0], [-118, -29, 0], [-89, -46, 0], [-40, -55, 0], [40, -55, 0], [89, -46, 0], [118, -29, 0]],
		"boosts": [[0.05, 0.0], [0.55, 0.0]],
		"boxes": [0.2, 0.45, 0.7, 0.95],
		"mud": [[0.3, 0.0, 3.5], [0.8, 0.0, 3.5]]},
	{"id": "egypt", "name": "Pharaoh's Run", "theme": "egypt", "width": 16.0, "edge": "grass", "grip": 0.95, "laps": 3,
		"pts": [[117, -58, 1.5], [106, -15, 2.8], [83, 15, 2.8], [65, 36, 1.5], [49, 56, 0.2], [36, 97, 0.2], [-3, 121, 1.5], [-39, 91, 2.8], [-56, 58, 2.8], [-67, 33, 1.5], [-78, 11, 0.2], [-111, -20, 0.2], [-114, -63, 1.5], [-67, -76, 2.8], [-27, -73, 2.8], [2, -69, 1.5], [29, -67, 0.2], [75, -77, 0.2]],
		"boosts": [[0.07, 0.0], [0.4, 0.2], [0.74, -0.2]],
		"boxes": [0.16, 0.36, 0.6, 0.86],
		"mud": [[0.25, 0.25, 4.0], [0.5, -0.2, 4.5], [0.9, 0.2, 4.0]]},
	{"id": "france", "name": "Lavender Lanes", "theme": "france", "width": 15.0, "edge": "grass", "grip": 1.0, "laps": 3,
		"pts": [[128, 24, 4.4], [92, 51, 5.8], [60, 68, 5.8], [35, 95, 4.6], [-3, 94, 2.5], [-30, 69, 0.7], [-64, 66, 0.0], [-107, 53, 0.7], [-111, 15, 2.4], [-101, -19, 4.4], [-103, -57, 5.8], [-74, -85, 5.8], [-28, -77, 4.6], [2, -80, 2.5], [40, -92, 0.7], [68, -70, 0.0], [82, -40, 0.7], [115, -16, 2.4]],
		"boosts": [[0.05, 0.0], [0.35, -0.2], [0.65, 0.2], [0.9, 0.0]],
		"boxes": [0.13, 0.33, 0.55, 0.78],
		"mud": [[0.45, 0.2, 3.5]]},
	{"id": "viral", "name": "Viral Lap", "theme": "viral", "width": 16.0, "edge": "grass", "grip": 1.0, "laps": 2,
		"pts": [[191, 0, 3.0], [149, 31, 5.1], [113, 50, 6.0], [94, 72, 5.1], [66, 88, 3.0], [32, 93, 0.9], [0, 103, 0.0], [-41, 116, 0.9], [-82, 109, 3.0], [-108, 83, 5.1], [-136, 60, 6.0], [-172, 36, 5.1], [-186, 0, 3.0], [-166, -34, 0.9], [-140, -62, 0.0], [-112, -86, 0.9], [-69, -92, 3.0], [-28, -79, 5.1], [0, -79, 6.0], [34, -97, 5.1], [79, -105, 3.0], [121, -93, 0.9], [162, -72, 0.0], [197, -41, 0.9]],
		"boosts": [[0.03, 0.0], [0.16, 0.2], [0.29, -0.2], [0.41, 0.0], [0.54, 0.2], [0.66, -0.2], [0.79, 0.0], [0.91, 0.2]],
		"boxes": [0.07, 0.2, 0.32, 0.45, 0.57, 0.7, 0.82, 0.95],
		"mud": []},
	# The long ones (2026-12-26, owner: "2 laps around a LOOOOONG track"): about 4 km a lap, shapes found by a
	# search (bend radius, room between stretches). "stages": the lap drives through several themes.
	{"id": "grandtour", "name": "Grand Tour", "theme": "tour", "width": 16.0, "edge": "grass", "grip": 1.0, "laps": 2, "long": true, "stages": ["meadow", "france", "mountain", "snow"],
		"pts": [[-344, 64, 18.5], [-304, -26, 20.0], [-279, -77, 19.5], [-294, -128, 17.8], [-314, -216, 16.4], [-247, -318, 16.5], [-89, -339, 18.4], [33, -274, 21.5], [94, -241, 24.5], [172, -279, 26.0], [291, -299, 25.3], [384, -211, 22.5], [356, -66, 18.3], [261, 22, 13.8], [229, 63, 9.8], [285, 124, 6.5], [336, 231, 3.8], [260, 335, 1.6], [89, 341, 0.2], [-33, 277, 0.0], [-100, 256, 1.6], [-175, 284, 5.1], [-270, 277, 9.9], [-342, 188, 14.8]],
		"boosts": [[0.025, 0.0], [0.108, 0.2], [0.192, -0.2], [0.275, 0.0], [0.358, 0.2], [0.442, -0.2], [0.525, 0.0], [0.608, 0.2], [0.692, -0.2], [0.775, 0.0], [0.858, 0.2], [0.942, -0.2]],
		"boxes": [0.056, 0.147, 0.238, 0.329, 0.42, 0.511, 0.602, 0.693, 0.784, 0.875, 0.965],
		"mud": [[0.056, 0.22, 4.0], [0.181, -0.22, 4.0], [0.306, 0.22, 4.0], [0.431, -0.22, 4.0], [0.556, 0.22, 4.0], [0.681, -0.22, 4.0], [0.806, 0.22, 4.0], [0.931, -0.22, 4.0]]},
	{"id": "silkroad", "name": "Silk Road", "theme": "tour", "width": 16.0, "edge": "grass", "grip": 0.97, "laps": 2, "long": true, "stages": ["rome", "egypt", "desert", "japan"],
		"pts": [[254, -172, 6.1], [335, -110, 6.0], [367, -49, 6.1], [315, -7, 6.7], [213, 24, 7.5], [158, 55, 8.4], [187, 139, 9.3], [212, 279, 9.8], [175, 353, 10.0], [108, 303, 9.9], [45, 214, 9.4], [-6, 200, 8.9], [-96, 269, 8.2], [-233, 319, 7.4], [-311, 291, 6.4], [-283, 210, 5.3], [-213, 117, 4.1], [-191, 54, 2.7], [-258, -6, 1.5], [-337, -103, 0.5], [-332, -174, 0.0], [-247, -168, 0.2], [-154, -138, 1.0], [-111, -159, 2.2], [-78, -252, 3.7], [-3, -339, 5.1], [65, -353, 6.2], [98, -317, 6.7], [125, -268, 6.8], [176, -222, 6.5]],
		"boosts": [[0.025, 0.0], [0.108, 0.2], [0.192, -0.2], [0.275, 0.0], [0.358, 0.2], [0.442, -0.2], [0.525, 0.0], [0.608, 0.2], [0.692, -0.2], [0.775, 0.0], [0.858, 0.2], [0.942, -0.2]],
		"boxes": [0.056, 0.147, 0.238, 0.329, 0.42, 0.511, 0.602, 0.693, 0.784, 0.875, 0.965],
		"mud": [[0.056, 0.22, 4.0], [0.181, -0.22, 4.0], [0.306, 0.22, 4.0], [0.431, -0.22, 4.0], [0.556, 0.22, 4.0], [0.681, -0.22, 4.0], [0.806, 0.22, 4.0], [0.931, -0.22, 4.0]]},
	{"id": "midnight", "name": "Midnight Express", "theme": "city", "width": 15.0, "edge": "wall", "grip": 1.0, "laps": 2, "long": true,
		"pts": [[-304, 21, 16.7], [-321, -82, 15.1], [-312, -197, 13.7], [-249, -258, 12.6], [-153, -227, 12.0], [-71, -171, 11.4], [-17, -194, 10.7], [94, -292, 10.0], [265, -332, 9.3], [351, -268, 8.8], [311, -167, 8.5], [242, -80, 8.5], [244, -17, 8.3], [323, 83, 7.8], [354, 225, 7.0], [274, 285, 6.2], [152, 226, 6.0], [67, 161, 6.8], [17, 197, 8.8], [-94, 291, 11.6], [-244, 307, 14.6], [-316, 242, 16.9], [-313, 168, 18.0], [-300, 99, 17.8]],
		"boosts": [[0.025, 0.0], [0.108, 0.2], [0.192, -0.2], [0.275, 0.0], [0.358, 0.2], [0.442, -0.2], [0.525, 0.0], [0.608, 0.2], [0.692, -0.2], [0.775, 0.0], [0.858, 0.2], [0.942, -0.2]],
		"boxes": [0.056, 0.147, 0.238, 0.329, 0.42, 0.511, 0.602, 0.693, 0.784, 0.875, 0.965],
		"mud": []},
	{"id": "cinder", "name": "Cinder Coast", "theme": "lava", "width": 15.0, "edge": "fall", "grip": 1.0, "laps": 2, "long": true,
		"pts": [[117, -177, 5.5], [192, -163, 6.6], [244, -138, 8.4], [246, -111, 10.5], [211, -78, 12.7], [181, -41, 14.7], [200, -4, 16.2], [266, 55, 17.2], [314, 124, 17.5], [289, 146, 17.3], [203, 121, 16.7], [127, 103, 16.1], [111, 150, 15.7], [90, 263, 15.6], [32, 339, 16.0], [-9, 310, 16.8], [-27, 214, 17.8], [-46, 146, 19.0], [-98, 149, 20.0], [-202, 172, 20.7], [-284, 161, 21.0], [-273, 123, 20.8], [-202, 75, 20.2], [-154, 35, 19.2], [-186, 4, 18.1], [-269, -56, 16.8], [-314, -124, 15.5], [-284, -143, 14.2], [-207, -124, 12.9], [-147, -119, 11.5], [-124, -169, 10.0], [-87, -253, 8.5], [-29, -300, 7.1], [8, -279, 5.9], [28, -227, 5.2], [60, -190, 5.0]],
		"boosts": [[0.025, 0.0], [0.108, 0.2], [0.192, -0.2], [0.275, 0.0], [0.358, 0.2], [0.442, -0.2], [0.525, 0.0], [0.608, 0.2], [0.692, -0.2], [0.775, 0.0], [0.858, 0.2], [0.942, -0.2]],
		"boxes": [0.056, 0.147, 0.238, 0.329, 0.42, 0.511, 0.602, 0.693, 0.784, 0.875, 0.965],
		"mud": []},
	{"id": "cloudline", "name": "Cloudline", "theme": "sky", "width": 17.0, "edge": "fall", "grip": 0.95, "laps": 2, "long": true,
		"pts": [[226, 44, 41.9], [346, 176, 49.0], [356, 308, 52.0], [229, 288, 50.6], [72, 145, 46.2], [7, 57, 40.9], [-48, 131, 36.2], [-220, 229, 32.9], [-347, 212, 30.9], [-308, 129, 29.1], [-208, 55, 27.1], [-177, 11, 24.6], [-246, -48, 22.2], [-320, -162, 20.6], [-300, -260, 19.9], [-203, -256, 19.6], [-90, -181, 18.9], [-16, -136, 17.1], [62, -168, 14.5], [196, -204, 12.2], [295, -180, 12.0], [289, -121, 15.4], [215, -57, 22.5], [163, -10, 32.2]],
		"boosts": [[0.025, 0.0], [0.108, 0.2], [0.192, -0.2], [0.275, 0.0], [0.358, 0.2], [0.442, -0.2], [0.525, 0.0], [0.608, 0.2], [0.692, -0.2], [0.775, 0.0], [0.858, 0.2], [0.942, -0.2]],
		"boxes": [0.056, 0.147, 0.238, 0.329, 0.42, 0.511, 0.602, 0.693, 0.784, 0.875, 0.965],
		"mud": []},
	{"id": "longway", "name": "The Long Way", "theme": "tour", "width": 16.0, "edge": "grass", "grip": 1.0, "laps": 2, "long": true, "stages": ["japan", "meadow", "desert", "france", "rome", "snow"],
		"pts": [[299, -39, 22.0], [469, -17, 21.9], [564, 53, 21.6], [458, 147, 21.4], [248, 167, 21.3], [133, 154, 21.2], [127, 214, 20.9], [137, 315, 20.2], [88, 360, 19.3], [-17, 318, 18.2], [-104, 239, 17.2], [-161, 191, 16.5], [-225, 189, 16.1], [-305, 206, 16.0], [-386, 187, 15.7], [-418, 98, 14.8], [-360, -13, 13.1], [-286, -78, 10.5], [-296, -130, 7.3], [-365, -207, 4.0], [-367, -284, 1.3], [-235, -305, 0.0], [-78, -237, 0.4], [-1, -178, 2.5], [42, -218, 6.0], [103, -314, 10.2], [190, -359, 14.4], [264, -281, 17.9], [252, -143, 20.3], [219, -62, 21.6]],
		"boosts": [[0.025, 0.0], [0.108, 0.2], [0.192, -0.2], [0.275, 0.0], [0.358, 0.2], [0.442, -0.2], [0.525, 0.0], [0.608, 0.2], [0.692, -0.2], [0.775, 0.0], [0.858, 0.2], [0.942, -0.2]],
		"boxes": [0.056, 0.147, 0.238, 0.329, 0.42, 0.511, 0.602, 0.693, 0.784, 0.875, 0.965],
		"mud": [[0.056, 0.22, 4.0], [0.181, -0.22, 4.0], [0.306, 0.22, 4.0], [0.431, -0.22, 4.0], [0.556, 0.22, 4.0], [0.681, -0.22, 4.0], [0.806, 0.22, 4.0], [0.931, -0.22, 4.0]]},
]

## Hidden shortcuts (owner 2026-12-26): track id -> [leaves the road at (lap fraction), comes back at, how far it
## runs on before bending in, the same at its far end]. Found by tools/find_road_rage_cuts.gd, which checks each one
## is drivable and touches no other stretch. build() turns them into side roads ("cuts").
const CUTS := {
	"speedway": [[0.1501, 0.3968, 1.15, 1.15]],
	"canyon": [[0.3581, 0.5333, 1.15, 1.15]],
	"frost": [[0.5531, 0.7054, 1.15, 1.15]],
	"magma": [[0.6242, 0.7736, 1.15, 1.15]],
	"japan": [[0.5294, 0.7227, 1.15, 1.15]],
	"mountain": [[0.3916, 0.5681, 1.15, 1.15]],
	"egypt": [[0.5441, 0.7203, 1.15, 1.15]],
	"france": [[0.5019, 0.6768, 1.15, 1.15]],
	"viral": [[0.4056, 0.5333, 1.15, 1.15]],
	"grandtour": [[0.5168, 0.6004, 1.0, 1.0]],
	"silkroad": [[0.23, 0.3114, 1.0, 1.0], [0.6554, 0.7367, 1.0, 1.0]],
	"cinder": [[0.013, 0.1018, 1.0, 1.0], [0.3467, 0.4355, 1.0, 1.0], [0.6089, 0.6977, 1.0, 1.0]],
	"longway": [[0.2102, 0.278, 1.0, 1.0], [0.7563, 0.8242, 1.0, 1.0]],
}
const CUT_HALF := 3.7    # half the width of a side road

## The campaign: ten cups, each harder than the last (owner 2026-12-26: "a longer campaign ... cups that get harder
## and harder"). "mirror": those races are driven on the track's mirror image. "ko": those races are Knockout (the
## last one at every checkpoint is out). "bonus": the track of the Coin Rush after the cup. "top": everyone's top
## speed (m/s), "skill": the rivals' speed against yours, "cuts": how often a rival takes a hidden shortcut, "class":
## how they drive (0-2, as the speed classes of a single race).
const CUPS := [
	{"id": "rookie", "name": "Rookie Cup", "tracks": [0, 1, 2], "bonus": 0, "class": 0, "top": 25.0, "skill": 0.88, "cuts": 0.0},
	{"id": "rage", "name": "Rage Cup", "tracks": [3, 4, 5], "ko": [0], "bonus": 5, "class": 1, "top": 26.5, "skill": 0.91, "cuts": 0.0},
	{"id": "voyager", "name": "Voyager Cup", "tracks": [6, 7, 8, 9], "ko": [3], "bonus": 7, "class": 1, "top": 28.0, "skill": 0.93, "cuts": 0.1},
	{"id": "heritage", "name": "Heritage Cup", "tracks": [10, 11, 12, 13], "ko": [0], "bonus": 13, "class": 1, "top": 29.0, "skill": 0.95, "cuts": 0.15},
	{"id": "longhaul", "name": "Long Haul Cup", "tracks": [14, 8, 15, 5], "ko": [1], "bonus": 14, "class": 1, "top": 30.0, "skill": 0.965, "cuts": 0.2},
	{"id": "mirror", "name": "Mirror Cup", "tracks": [0, 7, 3, 1, 9], "mirror": [0, 1, 2, 3, 4], "ko": [2], "bonus": 12, "class": 2, "top": 31.0, "skill": 0.975, "cuts": 0.3},
	{"id": "night", "name": "Midnight Cup", "tracks": [3, 16, 4, 13], "mirror": [2], "ko": [0], "bonus": 16, "class": 2, "top": 32.0, "skill": 0.985, "cuts": 0.35},
	{"id": "fire", "name": "Fire and Ice Cup", "tracks": [2, 17, 8, 4, 18], "mirror": [0, 2], "ko": [2], "bonus": 2, "class": 2, "top": 33.0, "skill": 0.995, "cuts": 0.45},
	{"id": "champion", "name": "Champion Cup", "tracks": [11, 15, 10, 12, 17], "mirror": [0, 1, 3], "ko": [2], "bonus": 11, "class": 2, "top": 34.0, "skill": 1.005, "cuts": 0.55},
	{"id": "crown", "name": "Crown of Rage", "tracks": [9, 14, 5, 13, 19], "mirror": [1, 2], "ko": [0, 2], "bonus": 19, "class": 2, "top": 35.0, "skill": 1.015, "cuts": 0.65},
]

static func count() -> int:
	return TRACKS.size()

static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

## The track as samples: {n, pos (Vector3 per sample), dir / right (Vector2 in x-z), curv (signed,
## + = bends right), length, plus the track's own fields, with boosts / boxes / mud placed on samples}.
## `mirror`: the track's mirror image (left bends become right ones).
static func build(index: int, mirror: bool = false) -> Dictionary:
	var flip := -1.0 if mirror else 1.0
	var def: Dictionary = TRACKS[index]
	var pts: Array = def.pts
	var m := pts.size()
	var dense: Array[Vector3] = []
	for i in m:
		var p: Array = []
		for k in [-1, 0, 1, 2]:
			var q: Array = pts[(i + k + m) % m]
			p.append(Vector3(q[0] * SCALE, q[2], q[1] * SCALE * flip))
		for j in 32:
			dense.append(_cr(p[0], p[1], p[2], p[3], j / 32.0))
	# lengths in the x-z plane (heights are gentle), then even steps
	var total := 0.0
	var acc: Array[float] = [0.0]
	for i in dense.size():
		var a := dense[i]
		var b := dense[(i + 1) % dense.size()]
		total += Vector2(b.x - a.x, b.z - a.z).length()
		acc.append(total)
	var n := int(round(total / STEP))
	var step := total / n
	var pos := PackedVector3Array()
	var j := 0
	for i in n:
		var want := i * step
		while acc[j + 1] < want:
			j += 1
		var u := (want - acc[j]) / maxf(acc[j + 1] - acc[j], 0.0001)
		pos.append(dense[j].lerp(dense[(j + 1) % dense.size()], u))
	var dir := PackedVector2Array()
	var right := PackedVector2Array()
	var curv := PackedFloat32Array()
	for i in n:
		var a := pos[(i - 1 + n) % n]
		var b := pos[(i + 1) % n]
		var d := Vector2(b.x - a.x, b.z - a.z).normalized()
		dir.append(d)
		right.append(Vector2(-d.y, d.x))
	for i in n:
		curv.append(dir[(i - 1 + n) % n].angle_to(dir[(i + 1) % n]) / (2.0 * step))
	var t := {"n": n, "pos": pos, "dir": dir, "right": right, "curv": curv, "step": step, "length": total, "index": index, "mirror": mirror,
		"long": bool(def.get("long", false)), "stages": def.get("stages", [])}
	for key in ["id", "name", "theme", "width", "edge", "grip", "laps"]:
		t[key] = def[key]
	var half: float = float(def.width) / 2.0
	t["half"] = half
	t["limit"] = half + (SHOULDER if def.edge == "grass" else 0.3)
	var boosts: Array = []
	for b in def.boosts:
		boosts.append({"i": int(float(b[0]) * n) % n, "d": float(b[1]) * float(def.width) * flip})
	t["boosts"] = boosts
	var boxes: Array = []
	for f in def.boxes:
		var bi := int(float(f) * n) % n
		for lane in [-0.3, -0.1, 0.1, 0.3]:
			boxes.append({"i": bi, "d": lane * float(def.width)})
	t["boxes"] = boxes
	var mud: Array = []
	for z in def.mud:
		mud.append({"i": int(float(z[0]) * n) % n, "d": float(z[1]) * float(def.width) * flip, "r": float(z[2])})
	t["mud"] = mud
	t["cuts"] = []
	for c in CUTS.get(str(def.id), []):
		t.cuts.append(cut(t, c))
	return t

## A hidden shortcut as a road of its own: {i0, i1 (main samples it joins), span, n, step, half, pos, dir, right, curv,
## a, b (its first and last sample clear of the main road), m / md (per sample: the nearest main sample near its ends
## and the metres right of the centre line there; m = -1 where the main road is out of reach), pad (a boost pad)}.
static func cut(t: Dictionary, c: Array) -> Dictionary:
	var n: int = t.n
	var i0 := int(float(c[0]) * n)
	var i1 := int(float(c[1]) * n)
	var p0: Vector3 = t.pos[i0]
	var p1: Vector3 = t.pos[i1]
	var go := Vector2(p1.x - p0.x, p1.z - p0.z)
	var s0 := signf(go.dot(t.right[i0]))
	var s1 := signf(-go.dot(t.right[i1]))
	p0 = at(t, i0, s0 * float(t.half) * 0.55)
	p1 = at(t, i1, s1 * float(t.half) * 0.55)
	var a := Vector2(p0.x, p0.z)
	var b := Vector2(p1.x, p1.z)
	var chord := a.distance_to(b)
	var ta: Vector2 = t.dir[i0] * chord * float(c[2])
	var tb: Vector2 = t.dir[i1] * chord * float(c[3])
	var dense: Array[Vector2] = []
	for j in 121:
		var u := j / 120.0
		var u2 := u * u
		var u3 := u2 * u
		dense.append(a * (2.0 * u3 - 3.0 * u2 + 1.0) + ta * (u3 - 2.0 * u2 + u) + b * (3.0 * u2 - 2.0 * u3) + tb * (u3 - u2))
	var acc: Array[float] = [0.0]
	for j in 120:
		acc.append(acc[j] + dense[j].distance_to(dense[j + 1]))
	var length: float = acc[120]
	var cn := maxi(8, int(round(length / STEP)) + 1)
	var step := length / (cn - 1)
	var flat := PackedVector2Array()
	var k := 0
	for j in cn:
		var want := minf(j * step, length)
		while k < 119 and acc[k + 1] < want:
			k += 1
		flat.append(dense[k].lerp(dense[k + 1], clampf((want - acc[k]) / maxf(acc[k + 1] - acc[k], 0.0001), 0.0, 1.0)))
	var out := {"i0": i0, "i1": i1, "span": i1 - i0, "n": cn, "step": step, "length": length, "half": CUT_HALF, "s0": s0, "s1": s1}
	var pos := PackedVector3Array()
	var dir := PackedVector2Array()
	var right := PackedVector2Array()
	var curv := PackedFloat32Array()
	var m := PackedInt32Array()
	var md := PackedFloat32Array()
	for j in cn:
		var d := (flat[mini(j + 1, cn - 1)] - flat[maxi(j - 1, 0)]).normalized()
		dir.append(d)
		right.append(Vector2(-d.y, d.x))
	for j in cn:
		curv.append(dir[maxi(j - 1, 0)].angle_to(dir[mini(j + 1, cn - 1)]) / (2.0 * step))
		# the main road near the two mouths
		var best := -1
		var best_d := INF
		var reach := int(minf(cn, 60))
		for w in ([[i0 - 6, i0 + reach]] if j < cn / 2 else [[i1 - reach, i1 + 6]]):
			for i in range(w[0], w[1] + 1):
				var q: Vector3 = t.pos[posmod(i, n)]
				var dd := Vector2(q.x, q.z).distance_squared_to(flat[j])
				if dd < best_d:
					best_d = dd
					best = posmod(i, n)
		var mp: Vector3 = t.pos[best]
		var side := (flat[j] - Vector2(mp.x, mp.z)).dot(t.right[best])
		var u := smoothstep(0.0, 1.0, float(j) / (cn - 1))
		var y := lerpf(p0.y, p1.y, u)
		var over := absf(side) - float(t.half)
		y = lerpf(mp.y, y, clampf(over / 12.0, 0.0, 1.0))    # level with the road where they meet
		if t.edge == "grass":     # never under the bank of the road it leaves
			for i in range(i0 - 8, i1 + 9, 2):
				var q: Vector3 = t.pos[posmod(i, n)]
				var far := Vector2(q.x, q.z).distance_to(flat[j]) - CUT_HALF - float(t.limit)
				if far > 0.0 and far < 34.0:
					y = maxf(y, lerpf(q.y, -0.6, far / 34.0) + 0.25 * clampf(far / 4.0, 0.0, 1.0))
		pos.append(Vector3(flat[j].x, y, flat[j].y))
		if sqrt(best_d) > float(t.limit) + CUT_HALF + 1.0:
			best = -1
		m.append(best)
		md.append(side)
	for pass_ in 3:              # and no steps in it
		for j in range(1, cn - 1):
			pos[j].y = (pos[j - 1].y + pos[j].y * 2.0 + pos[j + 1].y) / 4.0
	out["pos"] = pos
	out["dir"] = dir
	out["right"] = right
	out["curv"] = curv
	out["m"] = m
	out["md"] = md
	var ca := 0
	while ca < cn / 2 and absf(md[ca]) < float(t.half) + 0.2:
		ca += 1
	var cb := cn - 1
	while cb > cn / 2 and absf(md[cb]) < float(t.half) + 0.2:
		cb -= 1
	out["a"] = ca
	out["b"] = cb
	out["pad"] = (ca + cb) / 2
	return out

## The next cut mouth ahead: which one, or -1 (used by the computer drivers).
static func cut_after(t: Dictionary, idx: int, within: int) -> int:
	for c in t.cuts.size():
		var off := int(t.cuts[c].i0) - idx
		if off > 0 and off <= within:
			return c
	return -1

## A point on a cut: sample j (may be fractional), d metres to the right of its middle.
static func at_cut(c: Dictionary, fj: float, d: float) -> Vector3:
	var j := clampi(int(floor(fj)), 0, int(c.n) - 2)
	var u := clampf(fj - j, 0.0, 1.0)
	var r: Vector2 = (c.right[j] as Vector2).lerp(c.right[j + 1], u)
	var p: Vector3 = (c.pos[j] as Vector3).lerp(c.pos[j + 1], u)
	return Vector3(p.x + r.x * d, p.y, p.z + r.y * d)

## One race of a cup: {"track", "mirror", "ko"}.
static func race_of(cup: int, race: int) -> Dictionary:
	var c: Dictionary = CUPS[cup]
	return {"track": int(c.tracks[race]), "mirror": race in c.get("mirror", []), "ko": race in c.get("ko", [])}

## A point on the track: sample i (may be fractional), d metres to the right of the centre line.
static func at(t: Dictionary, fi: float, d: float) -> Vector3:
	var n: int = t.n
	var i0 := int(floor(fi))
	var u := fi - i0
	var a: Vector3 = t.pos[posmod(i0, n)]
	var b: Vector3 = t.pos[posmod(i0 + 1, n)]
	var r: Vector2 = t.right[posmod(i0, n)].lerp(t.right[posmod(i0 + 1, n)], u)
	var p := a.lerp(b, u)
	return Vector3(p.x + r.x * d, p.y, p.z + r.y * d)

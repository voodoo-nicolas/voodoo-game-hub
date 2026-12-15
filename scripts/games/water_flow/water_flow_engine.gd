extends RefCounted

## Water Flow (own levels and rules, 2026-11-30): draw lines with your finger
## to steer the water from the tap into the glass. Press Pour, the tap lets
## out drops, and the glass must fill to the line. Ink is limited; less ink =
## more stars. Some levels have walls, a second glass or a blocker.
## World: 600 x 900 units. Pure logic.

const W := 600.0
const H := 900.0
const DROP_R := 7.0
const GRAVITY := 900.0
const DROPS := 160
const POUR_RATE := 60.0      # drops per second
const LINE_T := 6.0          # half thickness of a drawn line
const BOUNCE := 0.15
const FRICTION := 0.998
const SLIDE := 0.98         # speed kept per substep while touching a wall
const PUSH_V := 60.0       # max speed one substep of drop-drop pushing may add

## Levels with more than one glass or liquid (owner 2026-12-04): "glasses" lists every
## glass as [x_centre, y_bottom, width, height, liquid], "taps" every tap as [x, y, liquid];
## "glass" / "tap" stay the first of each (older code reads them). Liquid 0 = water,
## 1 = orange juice. Each glass must fill to its line with ITS liquid; a glass with more
## than SPOIL drops of the other liquid is spoiled. "need" is per glass.
const SPOIL := 10

## Levels: tap [x, y], glass [x_centre, y_bottom, width, height], walls [[x0,y0,x1,y1], ...]
## (thick segments), need (fraction of DROPS in the glass), ink (max line length).
const LEVELS := [
	{"tap": [120, 120], "glass": [460, 860, 120, 130], "walls": [], "need": 0.21, "ink": 900},
	{"tap": [300, 100], "glass": [120, 860, 120, 130], "walls": [[200, 420, 600, 420]], "need": 0.21, "ink": 900},
	{"tap": [480, 100], "glass": [480, 860, 120, 130], "walls": [[380, 380, 600, 380]], "need": 0.21, "ink": 900},
	{"tap": [300, 90], "glass": [300, 860, 110, 140], "walls": [[150, 350, 450, 350]], "need": 0.19, "ink": 900},  # [2026-12-01] need was 0.21 (reached only through the leaky old physics)
	{"tap": [80, 100], "glass": [520, 600, 110, 120], "walls": [[400, 600, 600, 600]], "need": 0.18, "ink": 1000},
	{"tap": [300, 90], "glass": [300, 860, 100, 140], "walls": [[200, 300, 300, 420], [300, 420, 400, 300], [100, 650, 250, 650], [350, 650, 500, 650]], "need": 0.19, "ink": 1000},
	{"tap": [520, 90], "glass": [300, 860, 100, 130], "walls": [[200, 250, 200, 750], [400, 250, 400, 750]], "need": 0.17, "ink": 1100},
	{"tap": [300, 90], "glass": [530, 420, 100, 110], "walls": [[0, 600, 600, 600]], "need": 0.15, "ink": 1000},
	{"tap": [300, 90], "glass": [80, 860, 100, 130], "walls": [[0, 420, 260, 420], [340, 420, 600, 420], [150, 650, 600, 650]], "need": 0.17, "ink": 1200},
	{"tap": [300, 90], "glass": [300, 860, 90, 140], "walls": [[120, 250, 260, 330], [480, 250, 340, 330], [60, 500, 260, 560], [540, 500, 340, 560]], "need": 0.17, "ink": 1000},
	{"tap": [520, 90], "glass": [300, 520, 100, 110], "walls": [[150, 640, 450, 640], [300, 150, 300, 350]], "need": 0.15, "ink": 1100},
	{"tap": [80, 90], "glass": [520, 420, 90, 110], "walls": [[200, 250, 200, 600], [400, 400, 400, 900]], "need": 0.13, "ink": 1300},
	{"tap": [300, 90], "glass": [100, 600, 100, 110], "walls": [[0, 700, 600, 700], [250, 300, 350, 300]], "need": 0.15, "ink": 1000},
	{"tap": [80, 90], "glass": [300, 860, 100, 130], "walls": [[200, 200, 200, 500], [400, 350, 400, 700], [0, 650, 150, 650]], "need": 0.17, "ink": 1200},
	{"tap": [80, 90], "glass": [80, 860, 100, 130], "walls": [[200, 150, 200, 800], [0, 450, 120, 450]], "need": 0.17, "ink": 1400},
	{"tap": [300, 90], "glass": [300, 600, 100, 110], "walls": [[150, 720, 450, 720], [100, 300, 250, 300], [350, 300, 500, 300]], "need": 0.15, "ink": 1100},
	{"tap": [500, 90], "glass": [300, 860, 90, 130], "walls": [[380, 200, 380, 520], [220, 300, 220, 700], [0, 750, 150, 750], [450, 750, 600, 750]], "need": 0.16, "ink": 1400},
	{"tap": [300, 90], "glass": [100, 450, 90, 110], "walls": [[0, 560, 400, 560], [300, 200, 600, 200], [200, 250, 200, 380]], "need": 0.13, "ink": 1200},
	{"tap": [520, 90], "glass": [520, 520, 90, 110], "walls": [[380, 150, 380, 600], [380, 640, 600, 640]], "need": 0.13, "ink": 1300},
	{"tap": [80, 90], "glass": [300, 860, 80, 130], "walls": [[0, 250, 220, 250], [380, 250, 600, 250], [0, 500, 220, 500], [380, 500, 600, 500], [150, 720, 230, 720], [370, 720, 450, 720]], "need": 0.14, "ink": 1300},
	{"tap": [300, 90], "glass": [520, 860, 90, 130], "walls": [[200, 150, 200, 450], [400, 300, 400, 650], [0, 600, 300, 600]], "need": 0.16, "ink": 1500},
	{"tap": [300, 90], "glass": [300, 860, 80, 130], "walls": [[100, 200, 260, 280], [500, 200, 340, 280], [0, 420, 220, 420], [380, 420, 600, 420], [100, 600, 260, 680], [500, 600, 340, 680]], "need": 0.14, "ink": 1500},
	# ---- levels 23-44 [2026-12-12] composed (shelves fixed to a wall, pillars, funnels, tubes), made and solved by
	# tools/gen_water_flow.gd; the random mid-air bars they replace are kept below, commented out ----
	{"tap": [300, 90], "glass": [133, 642, 107, 120], "walls": [[0, 242, 380, 259], [600, 464, 265, 489], [0, 642, 216, 642]], "need": 0.17, "ink": 1000},
	{"tap": [300, 90], "glass": [407, 684, 105, 120], "walls": [[600, 248, 232, 292], [0, 463, 321, 479], [600, 684, 325, 684]], "need": 0.17, "ink": 1000},
	{"tap": [80, 90], "glass": [417, 860, 98, 120], "walls": [], "funnels": [[376, 416, 273, 61, 137]], "need": 0.16, "ink": 1000},
	{"tap": [80, 90], "glass": [300, 860, 92, 120], "walls": [], "funnels": [[251, 362, 247, 63, 142]], "need": 0.15, "ink": 1000},
	{"tap": [520, 90], "glass": [249, 860, 112, 120], "walls": [[0, 320, 312, 350]], "tubes": [[365, 561, 864, 51]], "need": 0.18, "ink": 1000},
	{"tap": [80, 90], "glass": [497, 860, 99, 120], "walls": [], "tubes": [[334, 598, 864, 51]], "need": 0.16, "ink": 1000},
	{"tap": [80, 90], "glass": [298, 860, 104, 120], "walls": [], "tubes": [[278, 369, 583, 74]], "need": 0.17, "ink": 1000},
	{"tap": [520, 90], "glass": [192, 860, 109, 120], "walls": [], "tubes": [[310, 281, 464, 70]], "need": 0.18, "ink": 1000},
	{"tap": [300, 90], "glass": [140, 597, 95, 120], "walls": [[0, 267, 327, 308], [600, 426, 273, 445], [0, 597, 217, 597]], "need": 0.15, "ink": 1000},
	{"tap": [520, 90], "glass": [109, 860, 92, 120], "walls": [[0, 233, 359, 254], [600, 454, 268, 481]], "need": 0.15, "ink": 1000},
	{"tap": [300, 90], "glass": [277, 860, 112, 120], "walls": [], "funnels": [[276, 260, 249, 63, 117]], "need": 0.18, "ink": 1000},
	{"tap": [300, 90], "glass": [211, 860, 98, 120], "walls": [[600, 617, 265, 642]], "funnels": [[312, 411, 273, 61, 114]], "need": 0.16, "ink": 1000},
	{"tap": [520, 90], "glass": [258, 860, 94, 120], "walls": [], "tubes": [[378, 527, 864, 45]], "need": 0.15, "ink": 1000},
	{"tap": [520, 90], "glass": [121, 642, 93, 120], "walls": [[0, 285, 359, 315], [0, 642, 197, 642]], "tubes": [[399, 526, 864, 43]], "need": 0.15, "ink": 1000},
	{"tap": [300, 90], "glass": [256, 860, 112, 120], "walls": [[0, 631, 314, 661]], "tubes": [[349, 269, 467, 68]], "need": 0.18, "ink": 1000},
	{"tap": [80, 90], "glass": [154, 860, 103, 120], "walls": [[600, 713, 254, 743]], "tubes": [[232, 380, 641, 68]], "need": 0.17, "ink": 1000},
	{"tap": [300, 90], "glass": [412, 860, 89, 120], "walls": [], "tubes": [[149, 657, 864, 46]], "funnels": [[235, 320, 241, 60, 128]], "need": 0.14, "ink": 1000},
	{"tap": [300, 90], "glass": [431, 860, 112, 120], "walls": [], "tubes": [[200, 607, 864, 46]], "funnels": [[253, 303, 226, 60, 134]], "need": 0.18, "ink": 1000},
	{"tap": [300,  90], "glass": [117,  560,  89,  120], "walls": [[0,  256,  325,  301],  [600,  451,  253,  485],  [0,  560,  191,  560]], "need": 0.14, "ink": 1000},
	{"tap": [300,  90], "glass": [269,  860,  88,  120], "walls": [[0,  649,  260,  674]], "funnels": [[248,  392,  276,  61,  131]], "need": 0.14, "ink": 1000},
	{"tap": [520,  90], "glass": [217,  860,  99,  120], "walls": [[0,  360,  371,  390]], "tubes": [[400,  540,  864,  44]], "need": 0.16, "ink": 1000},
	{"tap": [300,  90], "glass": [440,  860,  108,  120], "walls": [], "tubes": [[336,  276,  540,  63]], "need": 0.17, "ink": 1000},
	# replaced 2026-12-12 (bars floating in mid air, some through the glass):
	# {"tap": [300, 90], "glass": [330, 533, 108, 120], "walls": [[289, 564, 556, 585], [73, 607, 253, 640]], "need": 0.17, "ink": 800},
	# {"tap": [300, 90], "glass": [354, 627, 110, 120], "walls": [[95, 221, 248, 185], [122, 722, 425, 689], [140, 640, 260, 622]], "need": 0.18, "ink": 800},
	# {"tap": [300, 90], "glass": [345, 667, 111, 120], "walls": [[318, 406, 599, 378], [324, 253, 324, 383]], "need": 0.18, "ink": 800},
	# {"tap": [300, 90], "glass": [371, 602, 87, 120], "walls": [[364, 400, 600, 372], [327, 293, 585, 239], [319, 671, 600, 685]], "need": 0.14, "ink": 800},
	# {"tap": [300, 90], "glass": [267, 725, 114, 120], "walls": [[292, 167, 292, 412], [252, 292, 252, 482], [275, 160, 275, 264]], "need": 0.18, "ink": 800},
	# {"tap": [300, 90], "glass": [452, 717, 101, 120], "walls": [[422, 164, 422, 352], [150, 600, 330, 575], [327, 280, 600, 298], [183, 733, 350, 705]], "need": 0.16, "ink": 800},
	# {"tap": [80, 90], "glass": [330, 728, 89, 120], "walls": [[110, 745, 250, 735], [426, 83, 426, 260], [352, 249, 539, 274], [359, 472, 600, 518]], "need": 0.14, "ink": 800},
	# {"tap": [80, 90], "glass": [442, 650, 93, 120], "walls": [[380, 65, 380, 306], [312, 717, 522, 708], [177, 551, 330, 545]], "need": 0.15, "ink": 800},  # [2026-12-12] level 30: the shelf ran through the glass (was [177, 551, 470, 544]): impossible
	# {"tap": [80, 90], "glass": [197, 860, 106, 120], "walls": [[303, 528, 303, 686], [218, 657, 484, 611], [311, 754, 574, 722]], "need": 0.17, "ink": 900},
	# {"tap": [300, 90], "glass": [279, 860, 100, 120], "walls": [[269, 692, 443, 719], [337, 417, 600, 427]], "need": 0.16, "ink": 900},
	# {"tap": [520, 90], "glass": [373, 843, 104, 120], "walls": [[64, 587, 237, 565], [37, 259, 223, 247], [183, 379, 475, 337]], "need": 0.17, "ink": 950},
	# {"tap": [520, 90], "glass": [338, 860, 91, 120], "walls": [[360, 163, 360, 336], [385, 11, 385, 227]], "need": 0.15, "ink": 950},
	# {"tap": [80, 90], "glass": [378, 835, 85, 120], "walls": [[331, 235, 331, 448], [269, 350, 506, 328]], "need": 0.14, "ink": 950},
	# {"tap": [520, 90], "glass": [287, 860, 98, 120], "walls": [[68, 421, 283, 398], [208, 97, 208, 290]], "need": 0.16, "ink": 1000},
	# {"tap": [520, 90], "glass": [338, 860, 96, 120], "walls": [[353, 267, 353, 451], [124, 514, 429, 550]], "need": 0.15, "ink": 1000},
	# {"tap": [520, 90], "glass": [216, 860, 114, 120], "walls": [[285, 669, 506, 689], [298, 311, 298, 487], [273, 52, 273, 262]], "need": 0.18, "ink": 1050},
	# {"tap": [80, 90], "glass": [487, 860, 86, 120], "walls": [[267, 248, 534, 239], [223, 436, 223, 568]], "need": 0.14, "ink": 1050},
	# {"tap": [300, 90], "glass": [100, 860, 91, 120], "walls": [[177, 487, 177, 587], [285, 147, 285, 265]], "need": 0.15, "ink": 1100},
	# replaced 2026-12-13 (levels 41-44, random bars):
	# {"tap": [80, 90], "glass": [476, 860, 115, 120], "walls": [[372, 316, 372, 547], [331, 634, 536, 659]], "need": 0.18, "ink": 1150},
	# {"tap": [520, 90], "glass": [175, 860, 85, 120], "walls": [[169, 608, 339, 549], [371, 489, 600, 449]], "need": 0.14, "ink": 1150},
	# {"tap": [520, 90], "glass": [211, 860, 96, 120], "walls": [[389, 318, 389, 492], [323, 388, 600, 377]], "need": 0.15, "ink": 1150},
	# {"tap": [80, 90], "glass": [499, 852, 102, 120], "walls": [[277, 449, 277, 659], [237, 684, 458, 673], [368, 314, 368, 501]], "need": 0.16, "ink": 1350},
	# ---- levels 45+: two or three glasses, then two liquids (owner 2026-12-04); every one
	# checked by tools/test_water_flow_multi.gd with a drawn solution ----
	{"tap": [300, 90], "glass": [150, 860, 100, 120], "glasses": [[150, 860, 100, 120, 0], [450, 860, 100, 120, 0]], "walls": [], "need": 0.2, "ink": 1200},
	{"tap": [300, 90], "glass": [120, 860, 100, 120], "glasses": [[120, 860, 100, 120, 0], [480, 600, 100, 120, 0]], "walls": [[200, 720, 600, 720]], "need": 0.2, "ink": 1200},
	{"tap": [100, 90], "glass": [200, 560, 60, 70], "glasses": [[200, 560, 60, 70, 0], [420, 860, 100, 120, 0]], "walls": [[135, 420, 135, 560]], "need": 0.14, "ink": 1200},
	{"tap": [300, 90], "glass": [100, 860, 90, 120], "glasses": [[100, 860, 90, 120, 0], [300, 860, 90, 120, 0], [500, 860, 90, 120, 0]], "walls": [], "need": 0.08, "ink": 1300},
	{"tap": [250, 90], "glass": [110, 860, 100, 120], "taps": [[250, 90, 0], [350, 90, 1]], "glasses": [[110, 860, 100, 120, 0], [490, 860, 100, 120, 1]], "walls": [], "need": 0.18, "ink": 1200},
	{"tap": [150, 90], "glass": [240, 860, 90, 120], "taps": [[150, 90, 0], [450, 90, 1]], "glasses": [[240, 860, 90, 120, 0], [520, 600, 90, 120, 1]], "walls": [[0, 500, 180, 540]], "need": 0.1, "ink": 1200},
	{"tap": [250, 90], "glass": [110, 860, 100, 120], "taps": [[250, 90, 1], [350, 90, 0]], "glasses": [[110, 860, 100, 120, 1], [490, 860, 100, 120, 0]], "walls": [[0, 330, 90, 330], [510, 330, 600, 330], [230, 700, 370, 700]], "need": 0.15, "ink": 1000},
	{"tap": [250, 90], "glass": [100, 520, 90, 110], "taps": [[250, 90, 0], [350, 90, 1]], "glasses": [[100, 520, 90, 110, 0], [500, 860, 90, 120, 1]], "walls": [[0, 620, 250, 620], [300, 250, 300, 500]], "need": 0.14, "ink": 1200},
	# ---- 2026-12-05 (owner: more multi-glass / multi-liquid levels) ----
	{"tap": [300, 90], "glass": [150, 860, 100, 120], "glasses": [[150, 860, 100, 120, 0], [450, 600, 100, 120, 0]], "walls": [], "need": 0.18, "ink": 1200},
	{"tap": [300, 90], "glass": [480, 860, 100, 120], "glasses": [[480, 860, 100, 120, 0], [120, 600, 100, 120, 0]], "walls": [[400, 720, 0, 720]], "need": 0.2, "ink": 1200},
	{"tap": [500, 90], "glass": [400, 560, 60, 70], "glasses": [[400, 560, 60, 70, 0], [180, 860, 100, 120, 0]], "walls": [[465, 420, 465, 560]], "need": 0.14, "ink": 1200},
	{"tap": [250, 90], "glass": [110, 860, 100, 120], "taps": [[250, 90, 1], [350, 90, 0]], "glasses": [[110, 860, 100, 120, 1], [490, 860, 100, 120, 0]], "walls": [[0, 700, 50, 700]], "need": 0.18, "ink": 1200},
	{"tap": [250, 90], "glass": [110, 700, 100, 120], "taps": [[250, 90, 0], [350, 90, 1]], "glasses": [[110, 700, 100, 120, 0], [490, 700, 100, 120, 1]], "walls": [], "need": 0.18, "ink": 1200},
	{"tap": [450, 90], "glass": [360, 860, 90, 120], "taps": [[450, 90, 0], [150, 90, 1]], "glasses": [[360, 860, 90, 120, 0], [80, 600, 90, 120, 1]], "walls": [[600, 500, 420, 540]], "need": 0.1, "ink": 1200},
	{"tap": [350, 90], "glass": [500, 520, 90, 110], "taps": [[350, 90, 0], [250, 90, 1]], "glasses": [[500, 520, 90, 110, 0], [100, 860, 90, 120, 1]], "walls": [[600, 620, 350, 620], [300, 250, 300, 500]], "need": 0.14, "ink": 1200},
	# ---- 2026-12-09 (owner: more levels with several cups / several liquids) ----
	{"tap": [300, 90], "glass": [100, 860, 90, 120], "glasses": [[100, 860, 90, 120, 0], [300, 640, 90, 110, 0], [500, 860, 90, 120, 0]], "walls": [], "need": 0.08, "ink": 1300},
	{"tap": [250, 90], "glass": [110, 760, 100, 120], "taps": [[250, 90, 0], [350, 90, 1]], "glasses": [[110, 760, 100, 120, 0], [490, 860, 100, 120, 1]], "walls": [[0, 500, 60, 500]], "need": 0.16, "ink": 1100},
	# ---- 2026-12-12 (owner: tubes, pipes, funnels, gates, pressure plates). "sol" = a drawn solution, checked by
	# tools/test_water_flow_sol.gd ----
	{"tap": [150, 90], "glass": [450, 860, 100, 120], "walls": [[96, 380, 96, 420], [524, 600, 524, 718]], "plates": [[150, 420, 100, 0]], "gates": [[400, 715, 500, 715, 0, 0]], "need": 0.18, "ink": 700,
		"sol": [[[195, 440], [260, 490], [360, 580], [450, 670]]]},
	{"tap": [100, 90], "glass": [480, 860, 100, 120], "walls": [], "funnels": [[300, 300, 260, 60, 150]], "need": 0.18, "ink": 800,
		"sol": [[[90, 160], [205, 275]], [[290, 470], [400, 560], [480, 700]]]},
	{"tap": [500, 90], "glass": [140, 860, 100, 120], "walls": [], "tubes": [[300, 250, 520, 70]], "need": 0.18, "ink": 900,
		"sol": [[[500, 150], [330, 228]], [[300, 545], [230, 640], [140, 730]]]},
	{"tap": [300, 90], "glass": [100, 500, 100, 110], "walls": [[0, 500, 250, 500], [350, 500, 600, 500]], "plates": [[300, 350, 100, 0]], "gates": [[250, 500, 350, 500, 0, 1]], "need": 0.15, "ink": 700,
		"sol": [[[250, 345], [150, 380]]]},
]

var level := 0
var lines: Array = []        # drawn polylines (PackedVector2Array)
var ink_used := 0.0
var drops: Array = []        # [pos, vel] pairs as Vector2 x2
var released := 0
var pouring := false
var pour_t := 0.0
var settle_t := 0.0
var win_t := 0.0
const WIN_HOLD := 0.35
var finished := false
var won := false

func load_level(i: int) -> void:
	level = clampi(i, 0, LEVELS.size() - 1)
	lines.clear()
	ink_used = 0.0
	_build_walls()
	reset_water()

## [2026-12-12] Level furniture beyond plain walls (owner: tubes, pipes, funnels, gates, pressure plates):
##   "tubes":   [[x, y0, y1, width], ...]            two vertical walls the water can run down between
##   "funnels": [[cx, y, top_w, bottom_w, h], ...]    two slanted walls, wide at the top, narrow at the bottom
##   "gates":   [[x0, y0, x1, y1, id, starts_open], ...]  a wall that is there, or not, depending on its plate
##   "plates":  [[x, y, w, id], ...]                 a pad: PLATE_NEED drops resting on it flip every gate with
##                                                   its id for good (a closed gate opens, an open one shuts)
## Plain walls stay [x0, y0, x1, y1]; walls() returns every solid wall as [x0, y0, x1, y1, kind]
## (kind 0 plain, 1 tube, 2 funnel) so the look can differ without the physics knowing.
const PLATE_NEED := 4
var _walls: Array = []
var triggered := {}          # plate id -> true once pressed
var plate_down: Array = []   # per plate: drops on it right now

func _build_walls() -> void:
	_walls = []
	var sp := spec()
	for w in sp.walls:
		_walls.append([float(w[0]), float(w[1]), float(w[2]), float(w[3]), 0])
	for t in sp.get("tubes", []):
		var hw: float = float(t[3]) / 2.0
		_walls.append([t[0] - hw, t[1], t[0] - hw, t[2], 1])
		_walls.append([t[0] + hw, t[1], t[0] + hw, t[2], 1])
	for f in sp.get("funnels", []):
		var cx: float = f[0]
		_walls.append([cx - f[2] / 2.0, f[1], cx - f[3] / 2.0, f[1] + f[4], 2])
		_walls.append([cx + f[2] / 2.0, f[1], cx + f[3] / 2.0, f[1] + f[4], 2])

func walls() -> Array:
	return _walls

func gates() -> Array:
	return spec().get("gates", [])

func plates() -> Array:
	return spec().get("plates", [])

## Is gate gi solid right now?
func gate_closed(gi: int) -> bool:
	var g: Array = gates()[gi]
	var hit: bool = triggered.has(int(g[4]))
	return hit if int(g[5]) == 1 else not hit

func reset_water() -> void:
	drops.clear()
	released = 0
	pouring = false
	pour_t = 0.0
	settle_t = 0.0
	win_t = 0.0
	finished = false
	won = false
	triggered = {}
	plate_down = []
	plate_down.resize(plates().size())
	plate_down.fill(0)

func spec() -> Dictionary:
	return LEVELS[level]

func ink_left() -> float:
	return maxf(0.0, float(spec().ink) - ink_used)

## Adds a line (clipped to the ink left); returns the length used.
func add_line(pts: PackedVector2Array) -> float:
	if pouring or pts.size() < 2:
		return 0.0
	var out := PackedVector2Array([pts[0]])
	var used := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i].distance_to(out[-1])
		if used + seg > ink_left():
			break
		used += seg
		out.append(pts[i])
	if out.size() >= 2:
		lines.append(out)
		ink_used += used
	return used

func undo_line() -> void:
	if pouring or lines.is_empty():
		return
	var l: PackedVector2Array = lines.pop_back()
	for i in range(1, l.size()):
		ink_used -= l[i].distance_to(l[i - 1])
	ink_used = maxf(0.0, ink_used)

func pour() -> void:
	if not pouring:
		pouring = true

## Every tap as [x, y, liquid].
func taps() -> Array:
	var sp := spec()
	if sp.has("taps"):
		return sp.taps
	return [[sp.tap[0], sp.tap[1], 0]]

## Every glass as [x_centre, y_bottom, width, height, liquid].
func glasses() -> Array:
	var sp := spec()
	if sp.has("glasses"):
		return sp.glasses
	var g: Array = sp.glass
	return [[g[0], g[1], g[2], g[3], 0]]

## Liquids in this level (1 or 2).
func liquids() -> int:
	var n := 1
	for t in taps():
		n = maxi(n, int(t[2]) + 1)
	return n

## The glass as three thick segments (left wall, bottom, right wall); gi = which glass.
func glass_segs(gi: int = 0) -> Array:
	var g: Array = glasses()[gi]
	var cx: float = g[0]
	var by: float = g[1]
	var hw: float = g[2] / 2.0
	var gh: float = g[3]
	return [[Vector2(cx - hw - 8, by - gh), Vector2(cx - hw, by)], [Vector2(cx - hw, by), Vector2(cx + hw, by)], [Vector2(cx + hw, by), Vector2(cx + hw + 8, by - gh)]]

## In glass gi (default: any glass).
func in_glass(p: Vector2, gi: int = -1) -> bool:
	if gi < 0:
		for k in glasses().size():
			if in_glass(p, k):
				return true
		return false
	var g: Array = glasses()[gi]
	return absf(p.x - float(g[0])) < float(g[2]) / 2.0 + 4.0 and p.y > float(g[1]) - float(g[3]) and p.y < float(g[1])

## Drops of the glass's own liquid in glass gi (wrong = true: the other liquid).
func count_in_glass(gi: int = 0, wrong: bool = false) -> int:
	var n := 0
	var col: int = int(glasses()[gi][4])
	for d in drops:
		if (int(d[2]) != col) == wrong and in_glass(d[0], gi):
			n += 1
	return n

## How full glass gi is (1 = to its line).
func glass_fill(gi: int) -> float:
	return float(count_in_glass(gi)) / (float(DROPS) * float(spec().need))

## The emptiest glass's fill: the level is won when this reaches 1.
func fill() -> float:
	var f := INF
	for gi in glasses().size():
		f = minf(f, glass_fill(gi))
	return f

## The first glass with too much of the wrong liquid, or -1.
func spoiled() -> int:
	if liquids() < 2:
		return -1
	for gi in glasses().size():
		if count_in_glass(gi, true) > SPOIL:
			return gi
	return -1

func _all_segs() -> Array:
	var out: Array = []
	for w in _walls:
		out.append([Vector2(w[0], w[1]), Vector2(w[2], w[3]), 9.0])
	for gi in gates().size():
		if gate_closed(gi):
			var g: Array = gates()[gi]
			out.append([Vector2(g[0], g[1]), Vector2(g[2], g[3]), 9.0])
	for p in plates():
		out.append([Vector2(float(p[0]) - float(p[2]) / 2.0, p[1]), Vector2(float(p[0]) + float(p[2]) / 2.0, p[1]), 6.0])
	for gi in glasses().size():
		for gs in glass_segs(gi):
			out.append([gs[0], gs[1], 5.0])
	for l in lines:
		for i in range(1, l.size()):
			out.append([l[i - 1], l[i], LINE_T])
	return out

func step(dt: float) -> void:
	if not pouring or finished:
		return
	var segs := _all_segs()
	var tl := taps()
	pour_t += dt
	_press_plates()
	while released < DROPS and released < int(pour_t * POUR_RATE):
		# [2026-12-01] a tighter jet (was x +-6, vx +-20, vy 60) so the pour reads as one stream
		var tap: Array = tl[released % tl.size()]   # several taps take turns
		drops.append([Vector2(float(tap[0]) + randf_range(-2, 2), float(tap[1]) + 20.0), Vector2(randf_range(-8, 8), 80.0), int(tap[2])])
		released += 1
	# [2026-12-01] owner: water went through the glass and drawn walls and the drops
	# "did whatever they want". Now position-based: small substeps, drops push apart,
	# then every wall check runs LAST and is swept (a drop that crossed a wall's
	# centre line since the last substep is put back on the side it came from), and
	# velocity is taken from the corrected move, so nothing is pushed through a wall.
	var grid := _seg_grid(segs)
	var sub := 2
	var h := dt / sub
	for _s in sub:
		var prev: Array = []
		var pred: Array = []
		prev.resize(drops.size())
		pred.resize(drops.size())
		for i in drops.size():
			var d: Array = drops[i]
			prev[i] = d[0]
			d[1] = (d[1] + Vector2(0, GRAVITY * h)) * FRICTION
			d[0] += d[1] * h
			pred[i] = d[0]
		var pairs := _pairs(DROP_R * 2.0)
		for _it in 2:
			_separate(pairs)
			for i in drops.size():
				_collide(drops[i], prev[i], segs, grid)
		# pushes between drops add only a little speed (all of it made drops explode)
		for i in drops.size():
			var d: Array = drops[i]
			d[1] += ((d[0] - pred[i]) / h * 0.5).limit_length(PUSH_V)
	_viscosity()
	drops = drops.filter(func(d): return d[0].y < H + 40.0 and d[0].x > -40.0 and d[0].x < W + 40.0)
	# [2026-12-09] owner: the win took too long after the glass was full. Won as soon as
	# every glass stays full (and none spoiled) for WIN_HOLD seconds, even mid-pour.
	if fill() >= 1.0 and spoiled() < 0:
		win_t += dt
		if win_t >= WIN_HOLD:
			finished = true
			won = true
			return
	else:
		win_t = 0.0
	if released >= DROPS:
		var moving := 0
		for d in drops:
			if d[1].length() > 40.0 and not in_glass(d[0]):
				moving += 1
		settle_t = settle_t + dt if moving < 4 else 0.0
		if settle_t > 1.0 or pour_t > 14.0:
			finished = true
			won = fill() >= 1.0 and spoiled() < 0

## Counts the drops resting on each plate; PLATE_NEED of them flips that plate's gates (and keeps them).
func _press_plates() -> void:
	var ps := plates()
	for pi in ps.size():
		var p: Array = ps[pi]
		var n := 0
		for d in drops:
			var q: Vector2 = d[0]
			if absf(q.x - float(p[0])) < float(p[2]) / 2.0 + 4.0 and q.y > float(p[1]) - 26.0 and q.y < float(p[1]) + 4.0:
				n += 1
		plate_down[pi] = n
		if n >= PLATE_NEED:
			triggered[int(p[3])] = true

## Segments binned into SEG_CELL cells (by their box grown by the touch distance).
const SEG_CELL := 40.0

func _seg_grid(segs: Array) -> Dictionary:
	var g := {}
	for si in segs.size():
		var sg: Array = segs[si]
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var r: float = DROP_R + float(sg[2])
		var ab := b - a
		# cached per frame: [3] normal, [4] box grown by the touch distance, [5] touch distance
		sg.append(Vector2(-ab.y, ab.x).normalized())
		sg.append(Rect2(a.min(b), (a - b).abs()).grow(r + 1.0))
		sg.append(r)
		var x0 := int(floor((minf(a.x, b.x) - r) / SEG_CELL))
		var x1 := int(floor((maxf(a.x, b.x) + r) / SEG_CELL))
		var y0 := int(floor((minf(a.y, b.y) - r) / SEG_CELL))
		var y1 := int(floor((maxf(a.y, b.y) + r) / SEG_CELL))
		for cx in range(x0, x1 + 1):
			for cy in range(y0, y1 + 1):
				var k := cx * 4096 + cy
				if g.has(k):
					g[k].append(si)
				else:
					g[k] = PackedInt32Array([si])
	return g

## Keeps one drop out of every wall near it; `from` = where it was last substep.
func _collide(d: Array, from: Vector2, segs: Array, grid: Dictionary) -> void:
	var p: Vector2 = d[0]
	var k1 := int(floor(from.x / SEG_CELL)) * 4096 + int(floor(from.y / SEG_CELL))
	var k2 := int(floor(p.x / SEG_CELL)) * 4096 + int(floor(p.y / SEG_CELL))
	var near := PackedInt32Array()
	if grid.has(k1):
		near.append_array(grid[k1])
	if k2 != k1 and grid.has(k2):
		near.append_array(grid[k2])
	if near.is_empty():
		return
	for si in near:
		var sg: Array = segs[si]
		p = d[0]
		var box: Rect2 = sg[4]
		if not box.has_point(p) and not box.has_point(from) and not box.intersects(Rect2(from.min(p), (from - p).abs())):
			continue
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var minr: float = sg[5]
		var nrm: Vector2 = sg[3]
		var side := 1.0 if (from - a).dot(nrm) >= 0.0 else -1.0
		var hit = Geometry2D.segment_intersects_segment(from, p, a, b)
		if hit != null:
			# crossed the centre line: back on the side it came from
			d[0] = hit + nrm * side * minr
			_stop_into(d, nrm * side)
			continue
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var diff: Vector2 = p - q
		var dist := diff.length()
		if dist < minr:
			var nn: Vector2 = diff / dist if dist > 0.001 else nrm * side
			d[0] = q + nn * minr
			_stop_into(d, nn)

## Removes the speed going into a wall (normal n points away from it) and drags the
## slide, so water runs down a ramp like water, not like a marble.
func _stop_into(d: Array, n: Vector2) -> void:
	var vn: float = d[1].dot(n)
	if vn < 0.0:
		d[1] -= vn * n
		d[1] *= SLIDE

## Pairs of drops closer than r, as a flat [i, j, i, j, ...] list. Grid of r-sized
## cells, each cell checked against itself and 4 forward neighbours (each pair once).
func _pairs(r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var grid := {}
	for i in drops.size():
		var p: Vector2 = drops[i][0]
		var k := int(floor(p.x / r)) * 4096 + int(floor(p.y / r))
		if grid.has(k):
			grid[k].append(i)
		else:
			grid[k] = PackedInt32Array([i])
	var r2 := r * r
	for k in grid:
		var a: PackedInt32Array = grid[k]
		for n in a.size():
			var pa: Vector2 = drops[a[n]][0]
			for m in range(n + 1, a.size()):
				if pa.distance_squared_to(drops[a[m]][0]) < r2:
					out.append(a[n])
					out.append(a[m])
		for off in [4096, -4096 + 1, 1, 4096 + 1]:
			if not grid.has(k + off):
				continue
			var b: PackedInt32Array = grid[k + off]
			for n in a.size():
				var pa: Vector2 = drops[a[n]][0]
				for m in b.size():
					if pa.distance_squared_to(drops[b[m]][0]) < r2:
						out.append(a[n])
						out.append(b[m])
	return out

## Neighbouring drops share a little of their speed, so the water moves as one body.
func _viscosity() -> void:
	var pairs := _pairs(DROP_R * 2.5)
	for q in range(0, pairs.size(), 2):
		var di: Array = drops[pairs[q]]
		var dj: Array = drops[pairs[q + 1]]
		var dv: Vector2 = (dj[1] - di[1]) * 0.1
		di[1] += dv
		dj[1] -= dv

## Drops push each other apart (pairs from _pairs).
func _separate(pairs: PackedInt32Array) -> void:
	for q in range(0, pairs.size(), 2):
		var i := pairs[q]
		var j := pairs[q + 1]
		var di: Array = drops[i]
		var dj: Array = drops[j]
		var diff: Vector2 = dj[0] - di[0]
		var dd := diff.length()
		if dd < DROP_R * 2.0:
			# [2026-12-01] drops on the very same spot used to stay stuck together
			var dir: Vector2 = diff / dd if dd > 0.0001 else Vector2.from_angle(float(i * 7 + j * 13))
			var push := dir * (DROP_R * 2.0 - dd) * 0.5
			di[0] -= push
			dj[0] += push

## Stars: 3 with at most half the ink, 2 with at most 80%, 1 otherwise.
func stars() -> int:
	var k := ink_used / float(spec().ink)
	return 3 if k <= 0.5 else (2 if k <= 0.8 else 1)

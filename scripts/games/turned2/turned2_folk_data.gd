extends RefCounted

## Turned (3D): the register of the city (docs/turned2/CITY_SCRIPT.md, "The people of the city"): who lives where, who works
## where and when, and where they go besides. Only data; turned2_folk.gd lives it.
##
## A person: "f" figure (games/turned2/people), "l" [hair, how tall, the dye of the clothes], "id" the name the errands and the
## lines know them by (left out: their own key), "h" the front door they live behind (turned2_town.gd, _market, _works: k.doors),
## "w" the day's stops on a weekday, "s" on Sunday, "o" on every other weekday instead of "w", "z" [asleep from, to],
## "shop" [door, opens, shuts] (makes the stops itself), "bite" = one she may feed on, "road" only on this road of the story.
## A stop: [from, to, where], hours, over midnight as 25, 26 ... where:
##   "room:spot"   inside a place of its own       "in:door"     behind a door nobody else goes through
##   "@spot"       out of doors, at a spot         "front:door"  before a door
##   "walk:round"  going round                     "visit:door"  with somebody at home

const PEOPLE := {
	# ---- her own street
	"mk_baker": {"f": "baker", "h": "st_n4", "w": [[3.6, 6.4, "in:sh_bakery"], [8.0, 15.0, "@market_baker"]], "s": [[10.0, 11.5, "church:pew0"]], "z": [20.0, 3.0]},
	"bakeress": {"f": "washer", "l": [Color(0.42, 0.24, 0.12), 1.0, Color(1.45, 1.30, 1.12)], "h": "st_n4", "w": [[6.0, 18.0, "bakery:p0"]], "s": [[10.0, 11.5, "church:pew1"]], "z": [21.5, 4.8]},
	"rentier": {"f": "gent", "l": [Color(0.70, 0.69, 0.67), 0.98, Color(0.86, 0.80, 0.70)], "h": "st_n4", "w": [[11.0, 13.0, "walk:mk_round"], [15.0, 18.0, "walk:mk_round"]],
		"o": [[11.0, 13.0, "walk:mk_round"], [15.0, 17.0, "visit:st_n7"], [20.0, 23.0, "bar:patron_3"]], "s": [[10.0, 11.5, "church:pew2"], [14.0, 17.0, "walk:gent"]], "z": [23.5, 8.0], "bite": true},
	"hatter": {"f": "parasol", "l": [Color(0.55, 0.36, 0.16), 0.97, Color(0.52, 0.86, 0.72)], "h": "st_n4", "shop": ["sh_hats", 10.0, 18.0], "s": [[10.0, 11.5, "church:pew3"]], "z": [22.5, 7.0]},
	"newspaper": {"f": "newspaper", "h": "st_n2", "w": [[6.5, 18.0, "walk:newspaper"]], "s": [[8.0, 13.0, "walk:newspaper"]], "z": [21.5, 5.0]},
	"paper_boy": {"f": "boy", "l": [Color(0.36, 0.17, 0.07), 1.05], "h": "st_n2", "w": [[7.0, 17.0, "@paper_boy"]], "s": [[10.0, 11.5, "church:pew4"]], "z": [20.0, 5.5]},
	"editor": {"f": "gent", "l": [Color(0.16, 0.10, 0.06), 1.0, Color(0.72, 0.84, 1.0)], "h": "st_n2", "shop": ["sh_courier", 8.0, 20.0], "z": [0.0, 7.0]},
	"tea": {"f": "flowers", "l": [Color(0.12, 0.09, 0.07), 1.0, Color(1.10, 0.74, 0.50)], "h": "st_n2", "shop": ["sh_tea", 10.0, 19.0], "s": [[14.0, 17.0, "visit:st_s3"]], "z": [22.5, 7.0]},
	"bookseller": {"f": "librarian", "l": [Color(0.74, 0.73, 0.70), 0.98, Color(0.72, 0.80, 0.94)], "h": "st_s1", "shop": ["sh_books", 10.0, 19.0], "s": [[13.0, 16.0, "@bench_read"]], "z": [0.0, 8.0]},
	"mk_books": {"f": "patron2", "h": "st_s1", "w": [[9.0, 18.0, "@market_books"]], "s": [[10.0, 11.5, "church:pew5"]], "z": [22.5, 7.0]},
	"toymaker": {"f": "vendor", "l": [Color(0.78, 0.76, 0.72), 0.94, Color(0.42, 0.52, 0.46)], "h": "st_s1", "w": [[9.0, 18.0, "@toymaker"]], "s": [[12.0, 17.0, "@toymaker"]], "z": [21.5, 7.0]},
	"manager": {"f": "gent", "l": [Color(0.46, 0.44, 0.42), 0.97, Color(1.0, 0.62, 0.55)], "h": "st_s1", "w": [[18.8, 24.5, "@manager"]], "s": [[18.8, 23.5, "@manager"]], "z": [2.0, 10.0]},
	"vendor": {"f": "vendor", "h": "st_s3", "w": [[7.0, 18.0, "@vendor"]], "s": [[12.0, 17.0, "@vendor"]], "z": [21.0, 5.0]},
	"gardener": {"f": "vendor", "l": [Color(0.62, 0.60, 0.56), 0.97, Color(0.62, 0.86, 0.58)], "h": "st_s3", "w": [[7.0, 18.0, "greenhouse:wait"]], "s": [[10.0, 11.5, "church:pew6"], [13.0, 16.0, "greenhouse:wait"]], "z": [21.0, 5.5]},
	"shopper": {"f": "widow", "l": [Color(0.40, 0.28, 0.18), 1.0, Color(1.5, 1.2, 1.0)], "h": "st_s3", "w": [[10.0, 12.5, "walk:mk_shops"], [15.0, 17.0, "walk:mk_shops"]],
		"o": [[9.0, 9.7, "bakery:p1"], [11.0, 13.0, "walk:mk_shops"], [15.0, 17.5, "visit:st_s4"]], "s": [[10.0, 11.5, "church:pew7"]], "z": [22.0, 7.0], "bite": true},
	"pawnbroker": {"f": "watcher", "l": [Color(0.06, 0.05, 0.045), 0.96, Color(0.66, 0.62, 0.58)], "h": "st_s3", "shop": ["sh_pawn", 9.0, 18.0], "z": [23.0, 7.0]},
	"healer": {"f": "healer", "h": "st_s4", "w": [[6.4, 7.4, "greenhouse:come"], [8.0, 20.0, "apothecary:healer"]], "s": [[10.0, 11.5, "church:pew8"], [14.0, 16.0, "greenhouse:come"]], "z": [22.5, 5.5]},
	"maid": {"f": "maid", "h": "st_s4", "w": [[8.0, 8.6, "bakery:p2"], [9.0, 12.0, "walk:maid"], [15.0, 17.0, "walk:maid"]], "s": [[10.0, 11.5, "church:pew9"], [14.0, 16.0, "visit:st_s6"]], "z": [21.5, 5.5], "bite": true},
	"nanny": {"f": "maid", "l": [Color(0.30, 0.14, 0.06), 1.02, Color(0.94, 0.78, 0.86)], "h": "st_s4", "w": [[10.0, 16.0, "walk:mk_quay"]], "s": [[13.0, 16.0, "walk:mk_quay"]], "z": [22.0, 6.5], "bite": true},
	"tavernkeep": {"f": "tavernkeep", "h": "st_s6", "w": [[16.5, 27.0, "bar:keeper"]], "o": [[14.0, 14.7, "bakery:p1"], [16.5, 27.0, "bar:keeper"]], "s": [[17.0, 20.0, "visit:st_s7"]], "z": [3.8, 12.0]},
	"seamstress": {"f": "maid", "l": [Color(0.09, 0.06, 0.05), 0.98, Color(0.66, 0.92, 0.80)], "h": "st_s6", "w": [[9.0, 18.0, "in:sh_tailor"]], "o": [[9.0, 18.0, "in:sh_tailor"], [18.6, 20.0, "church:pew3"]], "s": [[10.0, 11.5, "church:pew10"]], "z": [22.0, 7.0], "bite": true},
	"tailor": {"f": "patron2", "l": [Color(0.66, 0.65, 0.63), 1.0, Color(0.62, 0.74, 1.0)], "h": "st_s7", "shop": ["sh_tailor", 9.0, 18.0], "after": [[19.5, 22.0, "bar:patron_1"]], "s": [[10.0, 11.5, "church:pew11"]], "z": [23.0, 7.0]},
	"drinker": {"f": "patron1", "h": "st_s7", "w": [[12.0, 15.0, "@bench_s"], [18.0, 24.5, "bar:patron_0"]], "s": [[12.0, 17.0, "@bench_s"]], "z": [1.5, 10.0], "bite": true},
	"clockmaker": {"f": "watcher", "l": [Color(0.80, 0.79, 0.77), 0.95, Color(0.86, 0.74, 0.56)], "h": "st_n7", "shop": ["sh_clocks", 8.0, 17.0], "s": [[10.0, 11.5, "church:pew12"], [14.0, 16.0, "visit:sq_w"]], "z": [21.0, 6.5]},
	"coachman": {"f": "coachman", "h": "st_n7", "w": [[6.0, 20.0, "@coachman"], [20.5, 22.5, "bar:patron_4"]], "s": [[8.0, 19.0, "@coachman"]], "z": [23.0, 5.0]},
	"lodger": {"f": "patron2", "l": [Color(0.22, 0.13, 0.07), 1.02, Color(0.78, 0.96, 0.72)], "h": "st_n7", "w": [[13.0, 14.5, "@under_lamp"], [19.0, 23.5, "bar:patron_2"]], "s": [[14.0, 17.0, "visit:sq_e3"]], "z": [0.5, 9.0], "bite": true},
	# ---- the church square
	"clerk": {"f": "clerk", "h": "sq_n", "w": [[6.5, 20.4, "church:clerk"]], "s": [[7.0, 18.0, "church:clerk"]], "z": [22.0, 5.5]},
	"tearoom": {"f": "flowers", "l": [Color(0.66, 0.48, 0.24), 1.0, Color(0.80, 0.86, 1.14)], "h": "sq_w", "shop": ["sh_tearoom", 11.0, 20.0], "s": [[13.0, 19.0, "in:sh_tearoom"]], "z": [22.5, 8.0]},
	"mourner": {"f": "widow", "l": [Color(0.80, 0.79, 0.77), 0.93, Color(0.80, 0.84, 0.95)], "h": "sq_e1", "w": [[9.0, 13.0, "@mourner"], [14.5, 17.8, "@mourner"], [18.4, 20.0, "church:pew1"]],
		"s": [[10.0, 11.5, "church:pew13"], [13.0, 17.0, "@mourner"]], "z": [21.0, 7.0]},
	"gent": {"f": "gent", "h": "sq_e2", "w": [[10.0, 13.0, "walk:gent"], [16.0, 19.0, "walk:gent"], [20.5, 23.5, "in:sh_tearoom"]], "s": [[10.0, 11.5, "church:pew14"], [14.0, 18.0, "walk:gent"]], "z": [0.5, 8.0], "bite": true},
	"governess": {"f": "parasol", "l": [Color(0.20, 0.12, 0.07), 1.0, Color(0.72, 0.78, 1.10)], "h": "sq_e2", "w": [[10.0, 12.0, "walk:square"], [15.0, 17.0, "walk:square"]], "s": [[10.0, 11.5, "church:pew15"]], "z": [22.0, 7.0], "bite": true},
	"widow": {"f": "widow", "h": "sq_e3", "w": [[9.0, 11.0, "walk:widow"], [15.0, 17.0, "walk:widow"], [18.4, 20.0, "church:pew0"]], "s": [[10.0, 11.5, "church:pew16"], [14.0, 17.0, "visit:sq_e1"]], "z": [21.0, 7.0], "bite": true},
	"florist": {"f": "flowers", "l": [Color(0.34, 0.16, 0.07), 0.99, Color(0.84, 1.10, 0.70)], "h": "sq_s1", "shop": ["sh_flowers", 8.0, 18.0], "s": [[12.0, 15.0, "in:sh_flowers"]], "z": [21.5, 6.0]},
	"postman": {"f": "nightwatch", "l": [Color(0.30, 0.15, 0.06), 1.0, Color(1.75, 0.72, 0.66)], "h": "sq_s1", "w": [[7.0, 15.0, "walk:post"]], "s": [[10.0, 11.5, "church:pew17"]], "z": [21.0, 5.5]},
	"constable": {"f": "constable", "h": "sq_s3", "w": [[7.0, 19.0, "walk:beat"]], "s": [[7.0, 19.0, "walk:beat"]], "z": [21.0, 5.2]},
	"constable_n": {"f": "constable", "l": [Color(0.07, 0.05, 0.04), 1.03, Color(0.90, 0.92, 1.0)], "id": "constable", "h": "sq_s3", "w": [[19.0, 31.0, "walk:beat"]], "s": [[19.0, 31.0, "walk:beat"]], "z": [8.5, 16.0]},
	# ---- the market
	"grinder": {"f": "grinder", "h": "mk_e1", "w": [[10.0, 21.0, "@grinder"]], "s": [[12.0, 21.0, "@grinder"]], "z": [23.0, 8.0]},
	"flowers": {"f": "flowers", "h": "mk_e1", "w": [[8.0, 20.0, "@flowers"]], "s": [[12.0, 18.0, "@flowers"]], "z": [21.5, 6.0]},
	"photographer": {"f": "patron2", "l": [Color(0.05, 0.04, 0.035), 1.03, Color(0.72, 0.62, 0.86)], "h": "mk_e1", "w": [[9.0, 18.0, "@photographer"]], "s": [[11.0, 17.0, "@photographer"]], "z": [0.0, 7.5]},
	"lamplighter": {"f": "lamplighter", "h": "mk_e3", "w": [[15.0, 17.5, "@lamplighter"], [19.0, 29.6, "@mk_lamplighter"]], "s": [[15.0, 17.5, "@lamplighter"], [19.0, 29.6, "@mk_lamplighter"]], "z": [6.5, 13.0]},
	"boy": {"f": "boy", "h": "mk_e3", "w": [[8.0, 19.5, "@by_pump"]], "s": [[11.0, 19.0, "@by_pump"]], "z": [20.5, 7.0]},
	"reader": {"f": "washer", "h": "mk_e3", "w": [[10.0, 17.0, "@reader"]], "s": [[11.0, 17.0, "@reader"]], "z": [21.0, 6.5]},
	"messenger": {"f": "newspaper", "l": [Color(0.52, 0.30, 0.12), 0.97, Color(1.0, 0.76, 0.64)], "h": "mk_e3", "w": [[8.0, 18.0, "walk:mk_cross"]], "s": [[13.0, 16.0, "visit:ml_t4"]], "z": [21.5, 6.0], "bite": true},
	"dealer": {"f": "patron1", "h": "sh_flour", "w": [[6.0, 19.6, "@grain_dealer"]], "s": [[9.0, 18.0, "@grain_dealer"]], "z": [21.5, 4.6]},
	"cabman": {"f": "coachman", "h": "ml_h1", "w": [[6.0, 18.0, "@cabman"]], "s": [[6.0, 18.0, "@cabman"]], "z": [21.0, 4.0]},
	"cabman_n": {"f": "coachman", "l": [Color(0.10, 0.07, 0.05), 1.03, Color(1.0, 0.90, 0.78)], "id": "cabman", "h": "ml_h1", "w": [[18.0, 30.0, "@cabman"]], "s": [[18.0, 30.0, "@cabman"]], "z": [8.0, 15.5]},
	"watchman": {"f": "nightwatch", "h": "ml_h1", "w": [[19.2, 29.6, "@watchman"]], "s": [[19.2, 29.6, "@watchman"]], "z": [8.0, 16.0]},
	"bench_man": {"f": "docker", "h": "ml_lodge", "w": [[9.0, 13.0, "@bench_mill"], [18.6, 23.6, "@bench_quay"]], "s": [[9.0, 13.0, "@bench_mill"], [18.6, 23.6, "@bench_quay"]], "z": [1.0, 7.0]},
	"thief": {"f": "boy", "l": [Color(0.06, 0.045, 0.04), 0.93], "h": "ml_t5", "w": [], "s": [], "z": [21.5, 7.0]},
	# ---- Mill Street
	"gatekeeper": {"f": "nightwatch", "l": [Color(0.82, 0.81, 0.79), 0.96, Color(0.92, 0.80, 0.62)], "h": "ml_lodge", "w": [[5.6, 13.0, "front:ml_lodge"], [14.0, 20.0, "front:ml_lodge"]], "s": [[10.0, 16.0, "@bench_mill2"]], "z": [21.0, 5.0]},
	"overseer": {"f": "watcher", "l": [Color(0.24, 0.12, 0.05), 1.04, Color(0.74, 0.80, 0.86)], "h": "ml_h3", "w": [[6.6, 18.6, "mill:p5"]], "z": [22.5, 5.6]},
	"weaver": {"f": "washer", "l": [Color(0.08, 0.06, 0.05), 0.99, Color(0.80, 1.04, 1.10)], "h": "ml_t1", "w": [[7.0, 18.0, "mill:p0"]], "s": [[13.0, 16.0, "walk:mill_street"]], "z": [21.5, 5.6], "bite": true},
	"weaver_b": {"f": "maid", "l": [Color(0.60, 0.42, 0.20), 0.96, Color(1.0, 0.82, 0.66)], "h": "ml_t2", "w": [[7.0, 18.0, "mill:p1"]], "s": [[13.0, 16.0, "visit:ml_t1"]], "z": [21.5, 5.6], "bite": true},
	"weaver_c": {"f": "washer", "l": [Color(0.70, 0.69, 0.66), 0.95, Color(1.06, 0.88, 0.90)], "h": "ml_h2", "w": [[7.0, 18.0, "mill:p3"]], "z": [21.0, 5.6]},
	"founder": {"f": "foundryman", "h": "ml_t3", "w": [[6.0, 12.0, "in:foundry"], [12.0, 12.8, "front:foundry"], [12.8, 17.0, "in:foundry"]], "s": [[14.0, 17.0, "visit:ml_h2"]], "z": [21.0, 4.8]},
	"founder_b": {"f": "foundryman", "l": [Color(0.09, 0.06, 0.05), 1.04, Color(0.80, 0.94, 1.12)], "h": "ml_t4", "w": [[6.0, 17.0, "in:foundry"]], "o": [[6.0, 17.0, "in:foundry"], [18.5, 20.5, "visit:ml_t3"]], "z": [21.5, 4.8], "bite": true},
	"match_girl": {"f": "flowers", "l": [Color(0.50, 0.22, 0.08), 0.95, Color(0.94, 0.90, 0.74)], "h": "ml_t1", "w": [[7.0, 12.0, "in:match"], [12.0, 12.8, "front:match"], [12.8, 18.0, "in:match"]], "s": [[11.0, 14.0, "walk:mill_street"]], "z": [21.5, 5.6]},
	"match_girl_b": {"f": "maid", "l": [Color(0.12, 0.08, 0.06), 0.94, Color(1.16, 0.90, 0.62)], "h": "ml_t2", "w": [[7.0, 18.0, "in:match"]], "z": [21.5, 5.6]},
	"founders_wife": {"f": "maid", "l": [Color(0.34, 0.20, 0.10), 1.0, Color(0.80, 0.94, 0.84)], "h": "ml_t3", "w": [[10.0, 11.6, "walk:mill_street"], [15.0, 16.5, "visit:ml_t4"]], "s": [[14.0, 17.0, "walk:mill_street"]], "z": [21.5, 5.0], "bite": true},
	"porter": {"f": "docker", "l": [Color(0.10, 0.07, 0.05), 0.97, Color(0.80, 0.86, 0.72)], "h": "ml_t4", "w": [[7.0, 17.0, "walk:mk_barrow"]], "s": [[11.0, 13.0, "walk:mill_street"]], "z": [21.0, 5.0], "bite": true},
	"grandmother": {"f": "widow", "l": [Color(0.88, 0.87, 0.85), 0.90, Color(1.25, 1.05, 0.95)], "h": "ml_t5", "w": [], "s": [], "z": [20.5, 6.0]},
	"tea_pensioner": {"f": "gent", "l": [Color(0.84, 0.83, 0.80), 0.94, Color(0.94, 0.86, 0.72)], "h": "ml_h2", "w": [[9.5, 12.0, "@bench_mill2"], [14.5, 17.0, "@bench_mill2"]], "s": [[14.5, 17.0, "walk:mill_street"]], "z": [21.0, 7.0], "bite": true},
	# ---- the square of the new quarter
	"librarian": {"f": "librarian", "h": "hs_a", "w": [[9.0, 20.0, "library:p0"]], "s": [[14.0, 16.0, "walk:garden"]], "z": [23.0, 7.0]},
	"scholar": {"f": "gent", "l": [Color(0.60, 0.58, 0.55), 0.99, Color(0.80, 0.96, 0.84)], "h": "hs_a", "w": [[10.0, 13.0, "library:s1"], [14.5, 19.0, "library:s1"]], "s": [[11.0, 14.0, "walk:garden"]], "z": [0.0, 8.0], "bite": true},
	"chemist": {"f": "chemist", "h": "hs_b", "w": [[8.0, 18.5, "institute:p0"]], "s": [[14.0, 17.0, "walk:garden"]], "z": [23.5, 6.8]},
	"assistant": {"f": "patron1", "l": [Color(0.44, 0.24, 0.10), 1.0, Color(0.92, 0.86, 0.74)], "h": "hs_c", "w": [[8.0, 18.0, "institute:p1"]], "s": [[13.0, 16.0, "visit:hs_b"]], "z": [23.0, 7.0]},
	"doctor": {"f": "doctor", "h": "hs_c", "w": [[8.0, 13.0, "sanatorium:p0"], [14.0, 18.0, "sanatorium:p0"]], "s": [[9.0, 11.0, "sanatorium:p0"]], "z": [23.0, 6.8]},
	"nurse": {"f": "nurse", "h": "hs_d", "w": [[6.0, 18.0, "sanatorium:p1"]], "s": [[6.0, 18.0, "sanatorium:p1"]], "z": [21.0, 5.0]},
	"nurse_n": {"f": "nurse", "l": [Color(0.10, 0.07, 0.05), 0.98, Color(0.96, 0.96, 1.06)], "h": "hs_d", "w": [[18.0, 30.0, "sanatorium:p1"]], "s": [[18.0, 30.0, "sanatorium:p1"]], "z": [8.0, 15.5]},
	"patient": {"f": "patron1", "l": [Color(0.72, 0.70, 0.67), 0.96, Color(1.9, 1.85, 1.75)], "h": "sanatorium", "w": [[0.0, 24.0, "sanatorium:s0"]], "s": [[0.0, 24.0, "sanatorium:s0"]], "z": [22.0, 7.0]},
	"patient_b": {"f": "maid", "l": [Color(0.46, 0.26, 0.12), 0.97, Color(1.8, 1.7, 1.6)], "h": "sanatorium", "w": [[0.0, 24.0, "sanatorium:s1"]], "s": [[0.0, 24.0, "sanatorium:s1"]], "z": [22.0, 7.0]},
	"walker_out": {"f": "gent", "l": [Color(0.12, 0.09, 0.07), 1.02, Color(1.05, 0.80, 0.80)], "h": "hs_e", "w": [[10.0, 12.0, "walk:garden"], [15.0, 18.0, "walk:garden"], [20.0, 23.0, "walk:works_beat"]], "s": [[11.0, 16.0, "walk:garden"]], "z": [0.5, 8.5], "bite": true},
	"walker_wife": {"f": "parasol", "l": [Color(0.62, 0.42, 0.18), 0.99, Color(1.1, 0.70, 0.66)], "h": "hs_e", "w": [[14.0, 17.0, "walk:garden"]], "s": [[11.0, 16.0, "walk:garden"]], "z": [22.5, 8.0], "bite": true},
	"violinist": {"f": "patron2", "l": [Color(0.07, 0.05, 0.04), 1.05, Color(0.62, 0.60, 0.66)], "h": "hs_g", "w": [[12.0, 14.0, "@bench_g1"], [16.0, 19.0, "walk:works_beat"]], "s": [[13.0, 17.0, "@bench_g1"]], "z": [1.5, 10.5], "bite": true},
	"colonel": {"f": "gent", "l": [Color(0.90, 0.89, 0.87), 1.03, Color(0.96, 0.78, 0.62)], "h": "hs_g", "w": [[9.0, 11.5, "@bench_g2"], [15.0, 17.0, "@bench_g2"]], "s": [[10.0, 12.0, "@bench_g2"]], "z": [21.0, 6.5], "bite": true},
	"student": {"f": "witness", "l": [Color(0.40, 0.20, 0.08), 1.0, Color(1.0, 0.92, 0.80)], "h": "hs_f2", "w": [[12.0, 19.5, "library:s6"]], "o": [[9.0, 17.0, "institute:p3"]], "s": [[14.0, 17.0, "@bench_g1b"]], "z": [1.0, 8.0], "bite": true},
	"constable_w": {"f": "constable", "l": [Color(0.52, 0.30, 0.12), 0.98, Color(1.0, 1.0, 1.0)], "id": "constable", "h": "hs_f2", "w": [[8.0, 20.0, "walk:works_beat"]], "s": [[8.0, 20.0, "walk:works_beat"]], "z": [22.0, 6.0]},
	"constable_wn": {"f": "constable", "l": [Color(0.66, 0.65, 0.62), 1.0, Color(0.92, 0.94, 1.0)], "id": "constable", "h": "hs_f2", "w": [[20.0, 32.0, "walk:works_beat"]], "s": [[20.0, 32.0, "walk:works_beat"]], "z": [9.0, 16.5]},
	# ---- those who serve, those who are served, and the one who hunts them
	"devotee": {"f": "washer", "l": [Color(0.10, 0.08, 0.07), 1.0, Color(0.44, 0.42, 0.48)], "h": "hs_devotees", "w": [[6.4, 12.0, "front:hs_vampires"], [13.4, 20.0, "front:hs_vampires"]], "s": [[6.4, 12.0, "front:hs_vampires"], [13.4, 20.0, "front:hs_vampires"]], "z": [21.5, 5.0]},
	"devotee_b": {"f": "gent", "l": [Color(0.54, 0.52, 0.50), 1.02, Color(0.56, 0.58, 0.66)], "h": "hs_devotees", "w": [[20.5, 29.0, "front:research"]], "s": [[20.5, 29.0, "front:research"]], "z": [7.0, 14.0]},
	"devotee_c": {"f": "patron2", "l": [Color(0.34, 0.20, 0.10), 0.98, Color(0.50, 0.50, 0.56)], "h": "hs_f", "w": [[9.4, 18.5, "library:s3"]], "s": [[14.0, 17.0, "visit:hs_devotees"]], "z": [23.0, 7.0]},
	"devotee_d": {"f": "maid", "l": [Color(0.52, 0.34, 0.16), 0.97, Color(0.62, 0.56, 0.66)], "h": "hs_f", "w": [[8.0, 17.0, "in:sh_tearoom"]], "s": [[14.0, 17.0, "visit:hs_devotees"]], "z": [22.0, 6.0]},
	"parasol": {"f": "parasol", "h": "hs_vampires", "w": [[21.5, 25.5, "@teacher_near"]], "s": [[21.5, 25.5, "@teacher_near"]], "z": [6.0, 19.0], "road": "embrace"},
	"thin": {"f": "thin", "h": "hs_vampires", "w": [[20.5, 28.5, "research:p0"]], "s": [[20.5, 28.5, "research:p0"]], "z": [6.0, 19.0], "road": "embrace"},
	"grey": {"f": "grey", "h": "hs_vampires", "w": [[21.0, 28.0, "research:p1"]], "s": [[21.0, 28.0, "research:p1"]], "z": [6.0, 19.0], "road": "embrace"},
	"soldier": {"f": "soldier", "h": "hs_vampires", "w": [[22.0, 27.0, "walk:garden"]], "s": [[22.0, 27.0, "walk:garden"]], "z": [6.0, 19.0], "road": "embrace"},
	"silver": {"f": "silver", "h": "hs_hunter", "w": [[20.5, 28.5, "walk:hunt"]], "s": [[20.5, 28.5, "walk:hunt"]], "z": [6.5, 12.0], "road": "fight"},
	# ---- the harbor
	"crate_man": {"f": "docker", "l": [Color(0.42, 0.20, 0.08), 1.03, Color(0.80, 0.90, 1.05)], "id": "docker", "h": "hb_1", "w": [[18.8, 29.6, "@crate_man"]], "s": [[18.8, 29.6, "@crate_man"]], "z": [8.0, 15.0]},
	"docker_a": {"f": "docker", "h": "hb_1", "w": [[6.0, 18.0, "@docker_0"]], "z": [21.0, 5.0]},
	"docker_b": {"f": "docker", "l": [Color(0.10, 0.07, 0.05), 0.98, Color(1.0, 0.88, 0.74)], "h": "hb_1", "w": [[6.0, 18.0, "@docker_1"]], "z": [21.0, 5.0]},
	# ---- the cathedral hill
	"candlemaker": {"f": "vendor", "l": [Color(0.6, 0.58, 0.54), 1.0, Color(0.96, 0.9, 0.7)], "h": "hl_s1", "shop": ["sh_candles", 8.0, 18.0], "s": [[10.0, 12.0, "@bench_hl1"]], "z": [21.5, 6.0]},
	"candle_wife": {"f": "washer", "l": [Color(0.4, 0.24, 0.12), 0.99, Color(1.2, 1.0, 0.74)], "h": "hl_s1", "w": [[9.0, 11.5, "walk:close"], [15.0, 17.5, "@bench_hl1"]], "s": [[14.0, 17.0, "walk:close"]], "z": [22.0, 6.5], "bite": true},
	"bellringer": {"f": "docker", "l": [Color(0.72, 0.7, 0.66), 0.97, Color(0.78, 0.8, 0.9)], "h": "hl_s2", "w": [[6.5, 8.0, "front:bells"], [11.5, 13.0, "front:bells"], [17.5, 19.0, "front:bells"], [19.5, 22.0, "walk:close"]], "s": [[8.0, 13.0, "front:bells"]], "z": [23.0, 5.5], "bite": true},
	"choirmaster": {"f": "gent", "l": [Color(0.16, 0.11, 0.08), 1.02, Color(0.66, 0.62, 0.74)], "h": "hl_s3", "w": [[10.0, 12.5, "walk:close"], [16.0, 18.0, "@bench_hl2"], [20.5, 23.0, "walk:close"]], "s": [[10.0, 13.0, "@bench_hl2"]], "z": [0.5, 8.0], "bite": true},
	"pilgrim": {"f": "witness", "l": [Color(0.52, 0.36, 0.2), 0.98, Color(0.74, 0.7, 0.6)], "h": "hl_s4", "w": [[7.0, 12.0, "front:cathedral"], [14.0, 19.0, "walk:cloister"], [21.0, 24.5, "walk:cloister"]], "s": [[7.0, 18.0, "front:cathedral"]], "z": [2.0, 5.5], "bite": true},
	"copyist": {"f": "patron2", "l": [Color(0.09, 0.07, 0.06), 1.0, Color(0.86, 0.8, 0.62)], "h": "hl_s5", "w": [[9.0, 17.0, "front:archive"], [19.0, 21.5, "walk:cloister"]], "s": [[12.0, 15.0, "walk:close"]], "z": [0.0, 7.5], "bite": true},
	"glazier": {"f": "foundryman", "l": [Color(0.3, 0.18, 0.1), 1.01, Color(0.72, 0.92, 1.04)], "h": "hl_s6", "w": [[7.0, 12.0, "@bench_hl3"], [13.0, 18.0, "walk:close"]], "s": [[15.0, 18.0, "@bench_hl3"]], "z": [22.0, 5.5], "bite": true},
	"landlady": {"f": "widow", "l": [Color(0.56, 0.54, 0.5), 0.97, Color(1.3, 0.9, 1.0)], "h": "hl_s7", "w": [[8.0, 10.0, "front:hl_s7"], [16.0, 19.0, "walk:hill_beat"]], "s": [[14.0, 17.0, "walk:close"]], "z": [22.5, 6.0], "bite": true},
	"embroiderer": {"f": "maid", "l": [Color(0.66, 0.64, 0.6), 0.96, Color(0.8, 0.66, 0.84)], "h": "hl_w1", "shop": ["sh_vestments", 9.0, 18.0], "s": [[13.0, 16.0, "@bench_hl3b"]], "z": [22.0, 6.5]},
	"housekeeper": {"f": "maid", "l": [Color(0.24, 0.15, 0.09), 1.02, Color(0.6, 0.62, 0.7)], "h": "hl_e2", "w": [[9.0, 11.0, "walk:hill_beat"], [14.0, 16.5, "walk:close"]], "s": [[14.0, 17.0, "visit:hl_e3"]], "z": [21.5, 5.5], "bite": true},
	"judge": {"f": "gent", "l": [Color(0.92, 0.91, 0.89), 1.0, Color(0.58, 0.56, 0.58)], "h": "hl_e3", "w": [[10.0, 12.0, "@bench_cm"], [15.0, 17.5, "walk:graves"]], "s": [[11.0, 15.0, "@bench_cm"]], "z": [21.0, 7.0], "bite": true},
	"piano_teacher": {"f": "parasol", "l": [Color(0.34, 0.16, 0.07), 1.0, Color(0.74, 0.92, 0.8)], "h": "hl_e4", "w": [[11.0, 13.0, "walk:hill_beat"], [18.0, 21.5, "walk:close"]], "s": [[14.0, 18.0, "walk:close"]], "z": [23.5, 8.0], "bite": true},
	"gravedigger": {"f": "docker", "l": [Color(0.2, 0.13, 0.08), 1.03, Color(0.6, 0.56, 0.46)], "h": "hl_n1", "w": [[7.0, 12.0, "walk:graves"], [13.0, 18.0, "@bench_cmb"]], "o": [[7.0, 12.0, "walk:graves"], [19.0, 23.5, "walk:graves"]], "s": [], "z": [2.0, 5.0], "bite": true},
	"stonecutter": {"f": "foundryman", "l": [Color(0.64, 0.62, 0.58), 0.98, Color(1.1, 1.08, 1.0)], "h": "hl_n2", "shop": ["sh_mason", 8.0, 17.0], "s": [[15.0, 17.0, "@bench_cm"]], "z": [21.0, 5.5]},
	"sleepless": {"f": "patron1", "l": [Color(0.42, 0.4, 0.38), 1.0, Color(0.7, 0.74, 0.9)], "h": "hl_n3", "w": [[21.0, 29.0, "walk:hill_beat"]], "s": [[21.0, 29.0, "walk:close"]], "z": [8.0, 14.0], "bite": true},
	"almswoman": {"f": "widow", "l": [Color(0.9, 0.89, 0.87), 0.91, Color(0.86, 0.9, 1.02)], "h": "hl_a1", "w": [[10.0, 12.5, "walk:cloister"], [15.0, 17.0, "@bench_hl3b"]], "s": [[14.0, 16.0, "visit:hl_a2"]], "z": [20.0, 6.0], "bite": true},
	"almsman": {"f": "gent", "l": [Color(0.86, 0.85, 0.82), 0.95, Color(0.8, 0.74, 0.62)], "h": "hl_a2", "w": [[9.0, 11.5, "@bench_hl2b"], [16.0, 18.0, "walk:cloister"]], "s": [[10.0, 12.0, "walk:cloister"]], "z": [20.5, 6.5], "bite": true},
	"old_sailor": {"f": "vendor", "l": [Color(0.84, 0.84, 0.84), 0.98, Color(0.62, 0.74, 0.96)], "h": "hl_a3", "w": [[11.0, 15.0, "@bench_hl1b"], [19.0, 21.5, "walk:hill_beat"]], "s": [[11.0, 16.0, "@bench_hl1b"]], "z": [23.2, 6.0], "bite": true},
	"knitter": {"f": "washer", "l": [Color(0.76, 0.74, 0.7), 0.94, Color(1.1, 0.72, 0.72)], "h": "hl_a4", "w": [[9.0, 12.0, "front:hl_a4"], [14.0, 18.5, "front:hl_a4"]], "s": [[14.0, 17.0, "visit:hl_a1"]], "z": [20.5, 6.0], "bite": true},
	"beadle": {"f": "nightwatch", "l": [Color(0.58, 0.56, 0.53), 1.02, Color(1.0, 0.66, 0.6)], "h": "hl_a5", "w": [[18.5, 29.5, "walk:cloister_beat"]], "s": [[18.5, 29.5, "walk:cloister_beat"]], "z": [8.0, 15.5]},
	"constable_h": {"f": "constable", "l": [Color(0.34, 0.2, 0.1), 1.0, Color(0.94, 0.96, 1.0)], "h": "hl_a6", "id": "constable", "w": [[8.0, 21.0, "walk:hill_beat"]], "s": [[8.0, 21.0, "walk:hill_beat"]], "z": [23.0, 6.5]},
	# ---- the station quarter
	"stationmaster": {"f": "watcher", "l": [Color(0.7, 0.69, 0.66), 1.02, Color(0.6, 0.64, 0.84)], "h": "rl_n1", "w": [[6.0, 12.0, "front:station"], [13.0, 20.0, "walk:platform"]], "s": [[8.0, 18.0, "front:station"]], "z": [22.0, 5.0]},
	"trunkmaker": {"f": "vendor", "l": [Color(0.12, 0.09, 0.07), 1.0, Color(0.9, 0.72, 0.52)], "h": "rl_n2", "shop": ["sh_trunks", 9.0, 18.0], "s": [[14.0, 17.0, "@bench_rl1b"]], "z": [22.0, 6.5]},
	"hotel_porter": {"f": "docker", "l": [Color(0.18, 0.12, 0.08), 1.03, Color(1.2, 0.6, 0.58)], "h": "rl_hotel", "w": [[7.0, 13.0, "front:rl_hotel"], [15.0, 23.0, "front:rl_hotel"]], "s": [[8.0, 20.0, "front:rl_hotel"]], "z": [0.0, 6.0], "bite": true},
	"traveler": {"f": "gent", "l": [Color(0.38, 0.26, 0.15), 1.0, Color(0.9, 0.84, 0.66)], "h": "rl_hotel", "w": [[9.0, 13.0, "@bench_rl1"], [15.0, 18.0, "walk:yard"], [20.0, 24.0, "walk:yard"]], "s": [[10.0, 18.0, "@bench_rl1"]], "z": [1.0, 8.0], "bite": true},
	"lady_suitcase": {"f": "parasol", "l": [Color(0.48, 0.3, 0.14), 0.98, Color(1.04, 0.78, 0.54)], "h": "rl_hotel", "w": [[10.0, 14.0, "@bench_pf"], [17.0, 20.0, "walk:platform"]], "s": [[10.0, 17.0, "@bench_pf"]], "z": [22.5, 7.5], "bite": true},
	"salesman": {"f": "patron2", "l": [Color(0.08, 0.06, 0.05), 1.01, Color(1.1, 0.9, 0.58)], "h": "rl_hotel", "w": [[8.0, 12.0, "walk:rail_beat"], [13.0, 17.0, "walk:yard"], [19.0, 23.0, "@bench_rl2"]], "s": [[11.0, 17.0, "@bench_rl2b"]], "z": [0.5, 7.5], "bite": true},
	"signalman": {"f": "lamplighter", "l": [Color(0.28, 0.17, 0.09), 0.99, Color(0.82, 0.84, 0.66)], "h": "rl_n4", "w": [[6.0, 11.0, "walk:platform"], [12.0, 18.0, "@bench_pf2"]], "s": [[10.0, 14.0, "walk:platform"]], "z": [21.0, 5.0], "bite": true},
	"ticket_clerk": {"f": "clerk", "l": [Color(0.5, 0.34, 0.18), 0.97, Color(0.84, 0.8, 0.72)], "h": "rl_e1", "w": [[8.0, 17.0, "in:station"], [18.5, 21.0, "walk:yard"]], "s": [[13.0, 17.0, "@bench_rl2"]], "z": [22.5, 6.5], "bite": true},
	"stoker": {"f": "foundryman", "l": [Color(0.06, 0.05, 0.04), 1.04, Color(0.7, 0.56, 0.48)], "h": "rl_w1", "w": [[6.0, 11.5, "in:retorts"], [11.5, 12.6, "front:retorts"], [12.6, 18.0, "in:retorts"], [19.0, 21.0, "walk:gas"]], "s": [[14.0, 18.0, "walk:gas"]], "z": [22.5, 4.8], "bite": true},
	"stoker_n": {"f": "foundryman", "l": [Color(0.44, 0.28, 0.14), 1.0, Color(0.86, 0.7, 0.56)], "h": "rl_w2", "w": [[18.0, 22.0, "in:retorts"], [22.0, 23.0, "front:retorts"], [23.0, 27.0, "in:retorts"], [27.2, 29.5, "walk:gas"]], "s": [[19.0, 23.0, "walk:gas"]], "z": [8.0, 15.0], "bite": true},
	"gas_collector": {"f": "patron1", "l": [Color(0.62, 0.6, 0.56), 0.98, Color(0.66, 0.72, 0.78)], "h": "rl_s1", "shop": ["sh_gasoffice", 9.0, 17.0], "s": [[14.0, 16.0, "walk:gas"]], "z": [22.0, 7.0]},
	"navvy": {"f": "docker", "l": [Color(0.54, 0.3, 0.12), 1.05, Color(0.92, 0.78, 0.6)], "h": "rl_c1", "w": [[7.0, 12.0, "walk:platform"], [13.0, 18.0, "walk:rail_beat"]], "s": [[12.0, 17.0, "@bench_crb"]], "z": [21.5, 5.0], "bite": true},
	"cinder_woman": {"f": "washer", "l": [Color(0.14, 0.11, 0.09), 0.97, Color(0.58, 0.56, 0.56)], "h": "rl_c2", "w": [[6.0, 11.0, "walk:cinder"], [14.0, 18.0, "walk:cinder"]], "s": [[11.0, 15.0, "walk:cinder"]], "z": [21.0, 5.0], "bite": true},
	"coalman": {"f": "foundryman", "l": [Color(0.1, 0.08, 0.07), 0.99, Color(0.5, 0.5, 0.52)], "h": "rl_c3", "w": [[7.0, 15.0, "walk:yard"]], "s": [[13.0, 17.0, "visit:rl_c4"]], "z": [20.5, 4.5], "bite": true},
	"laundress": {"f": "washer", "l": [Color(0.58, 0.4, 0.2), 1.01, Color(1.3, 1.26, 1.2)], "h": "rl_c4", "w": [[7.0, 11.0, "front:rl_c4"], [13.0, 17.0, "walk:cinder"]], "s": [[10.0, 13.0, "@bench_cr"]], "z": [21.5, 5.0], "bite": true},
	"engine_driver": {"f": "patron1", "l": [Color(0.66, 0.64, 0.6), 1.02, Color(0.64, 0.68, 0.8)], "h": "rl_c5", "w": [[8.0, 13.0, "@bench_pf2b"], [15.0, 19.0, "walk:platform"]], "s": [[10.0, 16.0, "@bench_pf2b"]], "z": [21.5, 5.5], "bite": true},
	"fortune_teller": {"f": "widow", "l": [Color(0.05, 0.04, 0.04), 1.0, Color(1.5, 0.7, 1.0)], "h": "rl_c6", "w": [[15.0, 23.5, "@bench_cr"]], "s": [[15.0, 23.5, "@bench_cr"]], "z": [1.0, 9.0], "bite": true},
	"wheeltapper": {"f": "nightwatch", "l": [Color(0.48, 0.46, 0.43), 0.98, Color(0.8, 0.9, 0.7)], "h": "rl_c7", "w": [[19.0, 29.0, "walk:platform"]], "s": [[19.0, 29.0, "walk:platform"]], "z": [8.0, 15.5], "bite": true},
	"constable_r": {"f": "constable", "l": [Color(0.6, 0.44, 0.22), 1.02, Color(0.9, 0.94, 1.0)], "h": "rl_c8", "id": "constable", "w": [[16.0, 28.0, "walk:rail_beat"]], "s": [[16.0, 28.0, "walk:rail_beat"]], "z": [6.0, 13.0]},
	# ---- under the city (out of their hole at every hour, or nearly)
	"tosher": {"f": "docker", "l": [Color(0.4, 0.37, 0.34), 1.0, Color(0.62, 0.54, 0.42)], "h": "sw_hole_camp", "w": [[7.0, 17.0, "walk:sw_tosh"], [18.6, 29.0, "@sw_fire0"]], "s": [[0.0, 24.0, "@sw_fire0"]], "z": [24.0, 24.5], "bite": true},
	"tosher_b": {"f": "vendor", "l": [Color(0.22, 0.14, 0.08), 0.97, Color(0.72, 0.66, 0.46)], "h": "sw_hole_camp", "w": [[19.0, 29.0, "walk:sw_tosh"], [30.4, 42.0, "@sw_fire1"]], "s": [[19.0, 29.0, "walk:sw_tosh"], [30.4, 42.0, "@sw_fire1"]], "z": [24.0, 24.5], "bite": true},
	"fire_woman": {"f": "washer", "l": [Color(0.52, 0.49, 0.46), 0.96, Color(0.7, 0.52, 0.44)], "h": "sw_hole_camp", "w": [[0.0, 24.0, "@sw_fire2"]], "s": [[0.0, 24.0, "@sw_fire2"]], "z": [24.0, 24.5], "bite": true},
	"ratcatcher": {"f": "grinder", "l": [Color(0.34, 0.3, 0.26), 0.98, Color(0.6, 0.58, 0.44)], "h": "sw_hole_rats", "w": [[0.0, 24.0, "@sw_ratman"]], "s": [[0.0, 24.0, "@sw_ratman"]], "z": [24.0, 24.5]},
	"beggar": {"f": "patron1", "l": [Color(0.6, 0.57, 0.52), 0.96, Color(0.56, 0.5, 0.42)], "h": "sw_hole_beg", "w": [[0.0, 24.0, "@sw_beg0"]], "s": [[0.0, 24.0, "@sw_beg0"]], "z": [24.0, 24.5], "bite": true},
	"beggar_b": {"f": "widow", "l": [Color(0.46, 0.42, 0.38), 0.94, Color(0.62, 0.54, 0.48)], "h": "sw_hole_beg", "w": [[0.0, 24.0, "@sw_beg1"]], "s": [[0.0, 24.0, "@sw_beg1"]], "z": [24.0, 24.5], "bite": true},
	"flusher": {"f": "nightwatch", "l": [Color(0.3, 0.2, 0.12), 1.0, Color(0.58, 0.7, 0.62)], "h": "sw_hole_rats", "w": [[0.0, 24.0, "walk:sw_flush"]], "s": [[0.0, 24.0, "walk:sw_flush"]], "z": [24.0, 24.5], "bite": true},
	"lost_man": {"f": "clerk", "l": [Color(0.2, 0.13, 0.08), 0.99, Color(0.9, 0.86, 0.8)], "h": "sw_hole_beg", "w": [[0.0, 24.0, "@sw_cistern"]], "s": [[0.0, 24.0, "@sw_cistern"]], "z": [24.0, 24.5], "bite": true},
	"smuggler": {"f": "docker", "l": [Color(0.08, 0.06, 0.05), 1.04, Color(0.56, 0.64, 0.74)], "h": "sw_hole_store", "w": [[0.0, 24.0, "@sw_smug0"]], "s": [[0.0, 24.0, "@sw_smug0"]], "z": [24.0, 24.5], "bite": true},
	"smuggler_b": {"f": "patron2", "l": [Color(0.44, 0.24, 0.1), 0.98, Color(0.64, 0.58, 0.7)], "h": "sw_hole_store", "w": [[0.0, 24.0, "walk:sw_smug"]], "s": [[0.0, 24.0, "walk:sw_smug"]], "z": [24.0, 24.5], "bite": true},
}

## Who lives behind a door: which of the three homes it is inside. (Doors that are not here are shops, works, or nobody's.)
const HOMES := {
	"st_n2": "home_b", "st_n4": "home_b", "st_n7": "home_a", "st_s1": "home_b", "st_s3": "home_a", "st_s4": "home_c", "st_s6": "home_a", "st_s7": "home_c",
	"sq_n": "home_a", "sq_w": "home_c", "sq_s1": "home_c", "sq_s3": "home_a", "sq_e1": "home_c", "sq_e2": "home_c", "sq_e3": "home_c",
	"mk_e1": "home_b", "mk_e3": "home_b", "sh_flour": "home_b",
	"ml_h1": "home_a", "ml_h2": "home_b", "ml_h3": "home_c", "ml_lodge": "home_a", "ml_t1": "home_b", "ml_t2": "home_b", "ml_t3": "home_b", "ml_t4": "home_a", "ml_t5": "home_b",
	"hs_a": "home_c", "hs_b": "home_c", "hs_c": "home_c", "hs_d": "home_a", "hs_e": "home_c", "hs_f": "home_a", "hs_f2": "home_a", "hs_g": "home_c",
	"hs_hunter": "hunter_home", "hs_vampires": "vampires", "hs_devotees": "devotees", "hb_1": "home_b",
	"hl_s1": "home_b", "hl_s2": "home_a", "hl_s3": "home_c", "hl_s4": "home_a", "hl_s5": "home_b", "hl_s6": "home_b", "hl_s7": "home_c", "hl_w1": "home_a", "hl_e2": "home_c", "hl_e3": "home_c", "hl_e4": "home_c", "hl_n1": "home_b", "hl_n2": "home_a", "hl_n3": "home_a", "hl_a1": "home_a", "hl_a2": "home_a", "hl_a3": "home_a", "hl_a4": "home_a", "hl_a5": "home_b", "hl_a6": "home_b",
	"rl_n1": "home_c", "rl_n2": "home_b", "rl_hotel": "home_c", "rl_n4": "home_a", "rl_e1": "home_a", "rl_w1": "home_b", "rl_w2": "home_b", "rl_s1": "home_a", "rl_c1": "home_b", "rl_c2": "home_b", "rl_c3": "home_b", "rl_c4": "home_b", "rl_c5": "home_a", "rl_c6": "home_a", "rl_c7": "home_b", "rl_c8": "home_a",
}
## Where people sit and stand at home, in this order.
const PLACES := {
	"home_a": ["s0", "p0", "s1", "p1", "p2"], "home_b": ["s0", "p0", "s1", "s2", "p1", "p2"], "home_c": ["s0", "s1", "p0", "s2", "p1", "p2"],
	"hunter_home": ["s0", "p0", "p1"], "vampires": ["s0", "s3", "p0", "p1", "s1", "p2"], "devotees": ["s0", "p0", "p1"], "sanatorium": ["s0", "s1"],
}
## The places with a room of their own behind the door: [front door, opens, shuts, on Sunday [opens, shuts] or [] for all day shut].
const ROOMS := {
	"bakery": ["sh_bakery", 6.0, 18.0, []], "apothecary": ["sh_apothecary", 8.0, 20.0, []], "bar": ["sh_bar", 17.0, 26.8, []], "church": ["church", 6.6, 20.3, [7.0, 18.0]],
	"greenhouse": ["greenhouse", 6.4, 18.0, [13.0, 16.0]], "library": ["library", 9.0, 20.0, []], "institute": ["institute", 8.0, 18.0, []], "sanatorium": ["sanatorium", 0.0, 24.0, [0.0, 24.0]],
	"mill": ["mill", 7.0, 18.0, []], "research": ["research", 20.5, 28.5, [20.5, 28.5]],
}
## Doors that are no house's of the kit: [x, z, the way in].
const DOORS := {"church": [104.0, -18.75, PI], "greenhouse": [41.4, 20.9, 0.0]}
## Places out of doors that no story had needed yet: [x, z, yaw, how].
const POSTS := {
	"bench_s": [99.06, 0.0, PI * 0.5, "sit"], "bench_mill": [33.95, 86.84, PI, "sit"], "bench_mill2": [33.25, 86.84, PI, "sit"], "under_lamp": [80.4, -4.0, 0.3, ""],
	"bench_g1": [82.45, 54.74, PI * 0.25, "sit"], "bench_g1b": [83.04, 54.15, PI * 0.25, "sit"], "bench_g2": [89.26, 54.44, -PI * 0.25, "sit"],
}
## Places inside the old rooms where nobody had to stand before: [x, z, yaw].
const INSIDE := {"bakery": {"p0": [3.2, 1.25, 0.0], "p1": [3.0, 3.05, PI], "p2": [4.3, 3.10, PI]}}
## Rounds: the corners; turned2_ways.gd finds the way from one to the next. (The others are the paths of the old streets.)
const ROUNDS := {
	"beat": [Vector2(14.0, -4.0), Vector2(60.0, -4.0), Vector2(90.0, -9.0), Vector2(112.0, -10.0), Vector2(118.0, 9.0), Vector2(94.0, 14.0), Vector2(84.0, 4.0), Vector2(40.0, 4.0), Vector2(14.0, 4.0)],
	"post": [Vector2(12.0, -4.0), Vector2(44.0, -4.0), Vector2(80.0, -4.0), Vector2(94.0, -15.0), Vector2(119.0, -7.0), Vector2(120.0, 8.0), Vector2(96.0, 16.0), Vector2(74.0, 4.0), Vector2(26.0, 4.0)],
	"square": [Vector2(93.0, -7.0), Vector2(110.0, -9.0), Vector2(114.0, 6.0), Vector2(98.0, 9.0)],
	"hunt": [Vector2(96.0, -13.0), Vector2(117.0, -10.0), Vector2(117.0, 10.0), Vector2(94.0, 13.0), Vector2(80.0, 4.0), Vector2(62.0, -4.0), Vector2(82.0, -4.0)],
	"garden": [Vector2(75.0, 50.0), Vector2(96.0, 50.0), Vector2(96.0, 64.0), Vector2(75.0, 64.0)],
	"works_beat": [Vector2(68.0, 44.5), Vector2(103.0, 45.0), Vector2(103.0, 69.0), Vector2(72.0, 69.5), Vector2(58.0, 79.3), Vector2(22.0, 79.3), Vector2(22.0, 84.8), Vector2(58.0, 84.8), Vector2(68.0, 68.0)],
	"close": [Vector2(-36.0, -40.0), Vector2(-5.0, -64.0), Vector2(26.0, -40.0), Vector2(-5.0, -29.0)],
	"hill_beat": [Vector2(-36.0, -29.5), Vector2(28.0, -29.5), Vector2(58.0, -44.0), Vector2(96.0, -44.0), Vector2(28.0, -48.0)],
	"cloister": [Vector2(-84.2, -60.0), Vector2(-56.3, -60.0), Vector2(-56.3, -34.3), Vector2(-84.2, -34.3)],
	"cloister_beat": [Vector2(-56.3, -58.0), Vector2(-56.3, -36.0), Vector2(-38.0, -32.0), Vector2(-38.0, -58.0)],
	"graves": [Vector2(50.0, -58.0), Vector2(94.0, -58.0), Vector2(94.0, -86.0), Vector2(50.0, -86.0)],
	"yard": [Vector2(-76.0, 80.0), Vector2(-28.0, 80.0), Vector2(-28.0, 97.0), Vector2(-76.0, 97.0)],
	"platform": [Vector2(-78.0, 117.0), Vector2(-28.0, 117.0)],
	"cinder": [Vector2(-78.0, 143.0), Vector2(-28.0, 143.0), Vector2(-28.0, 146.5), Vector2(-78.0, 146.5)],
	"gas": [Vector2(-96.0, 82.0), Vector2(-96.0, 106.0), Vector2(-101.0, 116.0), Vector2(-96.0, 139.0)],
	"rail_beat": [Vector2(-30.0, 82.0), Vector2(-76.0, 82.0), Vector2(-96.0, 100.0), Vector2(-76.0, 143.0), Vector2(-30.0, 143.0)],
	"sw_tosh": [Vector2(-31.4, 98.0), Vector2(-31.4, 50.0), Vector2(-10.0, 31.4), Vector2(-28.6, 6.0), Vector2(-28.6, 80.0)],
	"sw_flush": [Vector2(38.6, -20.0), Vector2(38.9, 22.0), Vector2(60.0, 28.6), Vector2(102.6, 16.0), Vector2(70.0, 31.4)],
	"sw_smug": [Vector2(124.0, 64.6), Vector2(106.0, 64.6), Vector2(102.6, 44.0), Vector2(105.4, 54.0)],
	"mill_street": [Vector2(20.0, 79.3), Vector2(57.0, 79.3), Vector2(57.0, 84.8), Vector2(20.0, 84.8)],
}
## How somebody stands at an old spot.
const HOW := {
	"market_books": "Idle_FoldArms_Loop", "mk_lamplighter": "Idle_Rail_Loop", "lamplighter": "Idle_Rail_Loop", "bench_quay": "sit", "bench_read": "sit",
	"manager": "Idle_FoldArms_Loop", "crate_man": "Idle_FoldArms_Loop", "docker_0": "Fixing_Kneeling",
	"bench_hl1": "sit", "bench_hl1b": "sit", "bench_hl2": "sit", "bench_hl2b": "sit", "bench_hl3": "sit", "bench_hl3b": "sit", "bench_cm": "sit", "bench_cmb": "sit", "bench_rl1": "sit", "bench_rl1b": "sit", "bench_rl2": "sit", "bench_rl2b": "sit", "bench_crb": "sit",
	"bench_pf": "sit", "bench_pf2": "sit", "bench_pf2b": "sit", "bench_cr": "sit", "sw_fire0": "sit", "sw_fire1": "sit", "sw_fire2": "sit", "sw_beg0": "sit", "sw_beg1": "sit",
}
## At prayer: x along the nave, z across. [bench 0..5, side, along it]
const PEWS := [[4, 1, -0.6], [4, -1, 0.5], [3, 1, 0.4], [3, -1, -0.5], [2, 1, -0.5], [2, -1, 0.6], [1, 1, 0.5], [1, -1, -0.4], [4, 1, 0.6], [4, -1, -0.6], [3, 1, -0.6], [3, -1, 0.6],
	[2, 1, 0.6], [2, -1, -0.5], [1, 1, -0.6], [1, -1, 0.6], [0, 1, 0.0], [0, -1, 0.0]]

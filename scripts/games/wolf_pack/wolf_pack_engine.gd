extends RefCounted

## Stonewater engine (docs: D:/Dev/Minigame Art/wolf/GAME_DESIGN_WOLFPACK.md).
## Pure logic, no Nodes, headless-testable. A world is built from a map + mission
## dictionary (wolf_pack_data.gd): campaign missions use premade maps, Quick Mission
## builds its own. The hero (a rank in the pack and a role), AI packmates, herds of
## deer / elk / bison with weak-target logic, rival wolves, scent posts, den defence,
## Sense, pack commands, bite-and-hold, pounce, rallying howl, pack hunger.
## The old arcade game is in git history (6318dcf8).

const TerrainGen = preload("res://scripts/games/wolf_pack/terrain_gen.gd")
const Data = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")
## Ground, water, cliffs, forest and snow (2026-12-12 world-gen pass: recipes per map type).
const T = preload("res://scripts/games/wolf_pack/wolf_pack_terrain.gd")
const Wild = preload("res://scripts/games/wolf_pack/wolf_pack_wild.gd")
const Places = preload("res://scripts/games/wolf_pack/wolf_pack_places.gd")
const Bed = preload("res://scripts/games/wolf_pack/wolf_pack_bed.gd")
const Life = preload("res://scripts/games/wolf_pack/wolf_pack_life.gd")

## World stretch (owner 2026-12-12: land like Thrust's, 3.5x bigger): every map and mission position is
## multiplied by WORLD_K when a world starts; wolves, prey and rivals run SPD_K times faster so a hunt
## is ~1.75x longer, not 3.5x, and the clock and hunger are eased to match.
const WORLD_K := 3.5
const SPD_K := 2.0
const TCELL := 32.0 * WORLD_K
## Climbing slows everybody, running downhill is a little faster; max_slope in the
## terrain options keeps every hill crossable (no cliffs).
const UPHILL := 3.0                # speed lost per unit of height climbed per terrain cell (64 px)
const SLOPE_MIN := 0.9             # steepest climb still keeps this share of the speed (0.7 until 2026-12-13: owner "you loose too much speed when going up hill")
const SLOPE_K := 1.2               # how fast a climb eats speed (3.0 until 2026-12-13)
const SLOPE_MAX := 1.15            # steepest run downhill
## Owner 2026-12-13: "crossing rivers should make a small splash, and not slow the wolf down. what slows the
## wolf: climbing a hill, sneaking, crossing deep water, crossing deep snow. Either way not so much as climbing
## a hill now." So: shallow water costs nothing (was 0.72), deep water 0.8 (was 0.5); deep snow see DEEP_SNOW.
const WADE := 1.0                  # shallow water
const SWIM := 0.8                  # deep water
## Owner 2026-12-13: "if the energy meter is completely drained, then you walk slowly, until it refills 50%".
const SPENT_SPEED := 0.5
const SPENT_UNTIL := 0.5
const DEEP_SNOW := 0.94            # off the trodden trail on a snowy map
const CHUNK := 1024.0

## Life stages (design §6). hp, bite, speed factor, stamina.
const STAGES := {
	"pup": {"hp": 40.0, "bite": 4.0, "speed": 0.80, "stamina": 60.0, "scale": 0.55},
	"juvenile": {"hp": 70.0, "bite": 8.0, "speed": 0.95, "stamina": 80.0, "scale": 0.8},
	"lone": {"hp": 100.0, "bite": 12.0, "speed": 1.00, "stamina": 100.0, "scale": 1.0},
	"leader": {"hp": 130.0, "bite": 16.0, "speed": 1.05, "stamina": 120.0, "scale": 1.1},
	"elder": {"hp": 110.0, "bite": 14.0, "speed": 0.95, "stamina": 90.0, "scale": 1.1},
}
## Pace (2026-12-12, owner: "fast paced"): the old trot was 230 px/s and a deer ran 360, so a hunt
## was a slow walk after a sprinter. Now a trot is 330, a sprint 545 and prey is quicker too, but
## it tires faster, so a chase is ten hard seconds, not forty.
const TROT := 330.0 * SPD_K
const SPRINT_MULT := 1.65
const SPRINT_COST := 30.0          # stamina per second
const STAM_REGEN := 16.0
const SENSE_TIME := 4.0
const SENSE_SHORT := 2.5           # before the Tracker rank
const SENSE_COOLDOWN := 7.0        # not used since 2026-12-13 (owner: "why is there a cooldown on senses?"): Sense is free
## Bite doubles as jump (owner 2026-12-13): a press with no prey near is a hop; with prey "close-ish" it is a
## leap onto the animal and a bite; held down it is the hold.
const JUMP_TIME := 0.42
const JUMP_REACH := 330.0          # "close-ish": a press inside this leaps at the animal
const JUMP_HOP := 1.3              # speed of a plain hop
const SCENT_SHOW := 5.0            # how long the trail stays lit after a Sense ends (owner 2026-12-13: "only when you hit sense, and few seconds later"; it was 14 s from the press, and always on for orders)
## Owner round 3, 2026-12-13: a bite reaches a little further (the wolves grew), sneaking, a solid Howl Point,
## the alpha's real tracks.
const BITE_REACH := 95.0           # 70 until then
const HOLD_REACH := 140.0          # a hold breaks past this (110 until then)
const SNEAK_SPEED := 0.45          # of a trot
const SNEAK_ALERT := 0.22          # of the distance at which prey notices a wolf
const LANDMARK_R := 105.0          # Howl Point's rock: nobody walks through it
const ALPHA_STEP := 56.0           # one of the alpha's prints per this much of her run
const HERD_K := 1.4                # every herd is this much bigger than its map says (owner 2026-12-13: "make more prey")

const ELK_DRAIN := 15.0            # stamina per second while fleeing
const ELK_REGEN := 7.0
const TIRED_AT := 0.4              # fraction of stamina at which a bite can hold

const COMMANDS := ["rally", "hold", "scout", "drive", "flank", "strike", "guard"]
const ROLES := {
	"chaser": {"name": "Dart", "speed": 1.06, "stamina": 130.0, "bite": 9.0, "natural": "drive"},
	"attacker": {"name": "Juniper", "speed": 1.0, "stamina": 100.0, "bite": 16.0, "natural": "flank"},
	"scout": {"name": "Whisper", "speed": 1.08, "stamina": 100.0, "bite": 8.0, "natural": "scout"},
	"guardian": {"name": "Boulder", "speed": 0.98, "stamina": 110.0, "bite": 13.0, "natural": "guard"},
	"leader": {"name": "Sable", "speed": 1.02, "stamina": 110.0, "bite": 12.0, "natural": "strike"},
}
## What the hero's own role changes (Quick Mission). Missing keys = 1.0 (fog = radius in cells).
const ROLE_MODS := {
	"pup": {"fog": 8, "stam": 1.0},                     # Campaign acts I: follows the alpha's orders
	"support": {"speed": 1.04, "stam": 1.15, "bite": 1.1, "fog": 8},   # Campaign act III: flanks and cuts off on orders
	"leader": {"fog": 7},
	"chaser": {"speed": 1.1, "stam": 1.3, "bite": 0.8, "fog": 8},
	"attacker": {"speed": 0.98, "bite": 1.4, "fog": 7},
	"scout": {"speed": 1.08, "stam": 1.1, "bite": 0.7, "sense_t": 1.6, "sense_cd": 0.6, "fog": 16},
}
const RIVAL_HP := 60.0
const BOSS_HP := 260.0
const RIVAL_SPEED := 340.0 * SPD_K
const WOLF_DOWN_SECS := 9.0

var rng := RandomNumberGenerator.new()
var seed_used: int = 1
var mapd := {}                    # the map dictionary this world was built from
var mission := {}
var W: float = 4096.0
var H: float = 3072.0
var TGW: int = 128
var TGH: int = 96
var FOG_W: int = 128
var FOG_H: int = 96
var den := Vector2(700, 2500)
var landmark := Vector2(2100, 1500)
var mud: Array = []               # Rect2
var tint := Color(0.95, 1.02, 0.88)
var relief: float = 9.0
var rank_i: int = 0
var role := "leader"
var abil: Array = []
var cmds_ok: Array = []
var raid_points: Array = []

var time: float = 0.0
var stage := "leader"
var hero := {}                    # p, v, face, hp, max_hp, stam, max_stam, down_t, inv
var pack: Array = []              # {role, name, p, v, hp, stam, max_stam, biting, down_t}
## Migrating herds (2026-12-16): herd group -> {pts, i (the stop it walks to), dir (+1 / -1), home (where the herd is
## now), pid (its place)}. By day the home walks the route, there and back; the animals follow it.
var routes := {}
const MIGRATE_SPD := 34.0         # px a second: a slow grazing walk, ~1 km in eight minutes
var _route_t := 0.0
var herd: Array = []              # {id, g, sp, p, v, hp, stam, max_stam, weak, kick_t, prog, alive, flee, wander, home}
var rivals: Array = []            # {id, p, v, hp, max_hp, boss, mode, home, alive, bite_t, flee_t, wander}
var posts: Array = []             # {p, marked}
var hunger: float = 70.0          # 0..100, the pack's belly
var command := "rally"
var target_id: int = -1
var sense_t: float = 0.0
var sense_cd: float = 0.0
var kills: int = 0
var kills_by := {}
var driven_off: int = 0
var downs: int = 0
var reached := false
var den_hp: float = 100.0
var waves_i: int = 0
var xp: int = 0
## Places a wolf can discover (2026-12-13, owner: "as you explore, you gain markers"): {id, kind, name, p, r,
## found}. Unfound ones show dark on the compass; reaching one finds it and puts it on the map.
var places: Array = []
var poi: Array = []               # the generated places of this land (wolf_pack_places.gd), added to `places`
const PLACE_REACH := 420.0
# Day and night (owner 2026-12-13: "day / night timer"), the open world only. clock: 0 = sunrise.
const DAY_LEN := 720.0               # seconds for one day and night
const NIGHT_FROM := 0.66
const NIGHT_TO := 0.95
const NIGHT_ALERT := 0.75            # prey notices a wolf from this much of the usual distance in the dark
var clock: float = 0.12
var day_n: int = 1
## The tide (2026-12-29, owner: "add swimming animals and a tide"), the open world's shore only: two low waters
## and two high waters every day, at the same hours (low at mid-morning and in the night), so a wolf can learn
## them. It is the day clock's, so nothing is saved. -1 = low water, 1 = high; the terrain turns it into where
## the sea stands (wolf_pack_terrain.gd `tide`).
const TIDE_LOW_AT := 0.3
var tide: float = 0.0
var tide_dir: int = 0             # 1 coming in, -1 going out (0 = not looked at yet)
# Skills that grow by use (owner 2026-12-13), the open world only: Agility by jumping (jumps reach further),
# Strength by biting and hunting (bigger bite), Speed by sprinting, Sneak by creeping near prey (prey notices
# later), Pack by howling, orders and group hunts (a rally lasts longer, the pack runs faster).
const SKILLS := ["agility", "strength", "speed", "sneak", "pack"]
const SKILL_MAX := 10
const SKILL_STEP := 40.0             # points to level 2; every level asks this much more than the one before
var skill_xp := {}
var _howl_xp_cd: float = 0.0
var map_k: float = WORLD_K           # the stretch this land was built with (WORLD_K x the map's "grow")
const HEAL_EVERY := 5.0              # seconds per point of health for a fed wolf
var hold_id: int = -1             # animal the hero is biting and holding
var hold_progress: float = 0.0    # 0..1 on that animal
var heir_used := false
var over := false
var outcome := ""                 # "" while playing, then "win" or "fail"
var fail_reason := ""             # "den", "time"
var trails: Array = []            # [animal id, pos, age]
var revealed := PackedByteArray()
var revealed_new := PackedInt32Array()   # cells uncovered since the map picture last looked (it repaints only those)
var revealed_gen := 0                     # +1 whenever the whole fog is replaced (new land, a load): repaint it all
var hgt := PackedFloat32Array()   # TGW x TGH heights 0..1, rebuilt from the seed (not saved)
var rally_t: float = 0.0
var rally_cd: float = 0.0
var pounce_cd: float = 0.0
## The open world (2026-12-13): free = no end, Sable hands out tasks; thirst; fish pools; closed regions.
var free: bool = false
var thirst: float = 100.0            # 0..100, the open world only
var drinking: bool = false
var fish: Array = []                 # [{p, t}]: a pool, and seconds until fish rise there again
var fish_caught: int = 0
var _fish_cd: float = 0.0
var regions: Array = []              # [{id, name, rect, pass, open}]
var _gate_t: float = 0.0
var task_id: String = ""
var order_spot0: int = 0
var order_fish0: int = 0
## Extras to find, hunt and eat (2026-12-16, owner: "adding in extras to find, hunt and eat").
## finds: [{id, kind, name, p, got}] old bones, antlers, feathers: walk up to one and keep it.
## carcasses: [{p, sp, meat}] an old kill: stand at it to eat; the meat is back at dawn.
## berries: [{p, n}] a bush: Bite beside it for a mouthful; picked clean until dawn.
## In the open world dead animals come back to their herd at dawn, so the land never empties.
var life = null                   # wolf_pack_life.gd in the open world (2026-12-22): herds as populations, wolves as individuals, territory
var wild = null                   # wolf_pack_wild.gd in the open world (bears, people, dogs, weather, the den's things)
var order_thing0: int = 0
var _herd_frame: int = 0
var order_bear0: int = 0
## 2026-12-28 (six more of Sable's tasks): what the wolf had done when the stage began.
var order_plant0: int = 0
var order_spring0: int = 0
var order_mark0: int = 0
var order_place0: int = 0
var order_sleep0: int = 0
var finds: Array = []
var carcasses: Array = []
## caches: [{p, meat, age}] meat the wolf buried when full (2026-12-17, the wolf-life audit: real wolves cache
## what they cannot eat and dig it up days later). Bite at a kill on a full belly buries some; it is eaten like a
## kill when hungry; it keeps CACHE_DAYS dawns.
var caches: Array = []
const CACHE_MAX := 3
const CACHE_MEAT := 30.0
const CACHE_DAYS := 3
var berries: Array = []
var berries_eaten: int = 0
var scavenged: int = 0
var eating := false
var in_cave := ""                 # the cave the hero rests in ("" = none)
var order_find0: int = 0
var order_berry0: int = 0
var order_scav0: int = 0
const FIND_REACH := 170.0
const MEAT := 45.0
const BERRY_N := 3
const BERRY_REACH := 190.0
const CARCASS_REACH := 210.0
const CAVE_R := 330.0
## The big land's places (2026-12-16, third round: wolf_pack_places.gd). Each kind's tier (map labels, compass
## range); kinds not listed are minor. A spring fills thirst, a rare plant mends and grows again at dawn.
const KIND_TIER := {"den": "major", "howl": "major", "water": "major", "fall": "major", "pass": "major", "cave": "major",
	"danger": "major", "bear": "major", "farm": "major", "cabin": "major", "mill": "major", "camp": "major", "tower": "major",
	"bridge": "major", "pasture": "major", "landmark": "major", "oldden": "major", "hcamp": "major", "peak": "major",
	"lighthouse": "major", "wreck": "major", "hut": "major",   # the Saltwind Shore, 2026-12-28
	"beacon": "major", "hermitage": "major", "whale": "major",   # the Far Isles, 2026-12-29
	"fish": "ground", "berries": "ground", "hunt": "ground", "migration": "ground"}
const REACH_K := {"major": 2.8, "minor": 1.4, "ground": 1.6}   # x PLACE_REACH; encounters and secrets: up close
const SPRING_R := 260.0
const PLANT_R := 200.0
const PLANT_HEAL := 35.0
var plants_eaten: int = 0
var springs_drunk: int = 0
var encounters_met: int = 0
var secrets_found: int = 0
var marker := Vector2(-1, -1)      # the player's own mark on the map (-1 = none)
var _spring_was := false
var _salt_was := false
var order_water: Vector2 = Vector2.ZERO
var spent: bool = false               # out of energy: a slow walk until half of it is back
var _wet: bool = false
var jump_t: float = 0.0              # seconds left in the air
var jump_kind: String = ""           # "hop" | "prey" | "rival"
var jump_from: Vector2 = Vector2.ZERO
var jump_id: int = -1
var jump_big: bool = false           # a sprinting Tracker's pounce: takes far more of the animal's wind
var jump_quiet: bool = false         # leapt out of a sneak
var _bite_prev: bool = false
var last_kill_p: Vector2 = Vector2.ZERO   # where the pack last brought an animal down (the "feed" order)
var order_off0: int = 0
var sprinting := false
var auto_t: float = 0.0
var hero_bite_t: float = 0.0
# Round 2 (2026-12-22): weight and feel. A tap is a short hop, a held press the full one; a Bite pressed in the
# air is kept for the landing; an animal that slipped out of reach a blink ago can still be bitten.
const GRIP_GO := 6.0               # speeding up (was 8.0 for everything): the wolf gathers itself
const GRIP_EASE := 8.0             # easing down to a slower pace
const GRIP_STOP := 11.0            # letting go of the stick: it stops quicker than it starts
const GRIP_TURN := 12.0            # reversing: plant the paws and turn
const JUMP_PEAK := 0.4             # the share of a jump spent rising (the fall is quicker at its end)
const JUMP_SHORT := 0.55           # a tapped hop's height
const JUMP_CUT_FALL := 0.8         # ...and how much faster it comes down
const BITE_BUFFER := 0.15
const BITE_GRACE := 0.14
var jump_scale: float = 1.0
var _jump_cut: bool = false
var _bite_buf: float = 0.0
var _grace_id: int = -1
var _grace_t: float = 0.0
var dodges: int = 0                  # lunges and charges jumped clear of
var primes: int = 0                  # herd leaders brought down
# Rival wolves fight in steps (close in, take a place round the wolf, wind up, lunge, recover).
const RIVAL_RING := 150.0          # where they hold, px from their target
const LUNGE_SPEED := 640.0
const LUNGE_TIME := 0.32
const LUNGE_HIT := 60.0
const RIVAL_RECOVER := 0.55        # after a lunge that bit
const RIVAL_WHIFF := 0.5           # extra after one that missed
const RIVAL_OPEN_K := 1.5          # a bite on a recovering rival counts this much
var _busy: int = 0                   # rivals winding up or lunging right now
# The herd's leader ("prime"): twice the reward, and the herd turns on a wolf that holds it.
const PRIME_HOLD := 1.5
const PRIME_KICK := 1.4
const PRIME_STAM := 1.2
const CHARGE_REST := 6.0   # s without a charge after one ends (minus 0.5 per rank, to 4.0)
const CHARGE_TELE := 0.75
const CHARGE_TIME := 1.1
const CHARGE_HIT := 78.0
var _def_t: float = 0.0
var _next_rival: int = 0
var terrain = null                # wolf_pack_terrain.gd: ground, water, cliffs, forest, snow
var weather := ""                 # "", "snow" or "blizzard" (the game draws the flakes; blizzards hide the land)
## Orders (Campaign acts I-III): the alpha calls them one after another.
## {k: go|bite|flank|cut|hold|spot|report, at: Vector2 (go / hold), r: radius px, n, sp, secs, text}
var orders: Array = []
var order_i: int = 0
var order_t: float = 0.0          # progress seconds (hold)
var order_kills0: int = 0         # kills when the order began
var order_target: int = -1
var order_count: int = 0          # orders finished (for the objective)
var spotted := {}                 # herd group -> true once the hero came near
var howled_t: float = 0.0         # a Howl tap this recently counts as a report
var reported := false
var alpha_yield := false          # the duel: the alpha gave way
var scent_t: float = 0.0          # trail lit for this long
var scent := {"pts": PackedVector2Array(), "kind": "", "to": Vector2.ZERO}
var _scent_cd: float = 0.0
var sneaking := false             # the hero creeps: slow, and prey notices only from close by
var alpha_trail := PackedVector2Array()   # where the alpha has really run, a point per stride (not saved)
var guide_scent := false          # pup missions: the trail to the goal is always on

## Builds the world. roster = the packmates' role ids (see ROLES); role = the hero's own.
func start(map_d: Dictionary, mission_d: Dictionary, rank_v: int, role_v: String, roster: Array) -> void:
	map_k = WORLD_K * float(map_d.get("grow", 1.0))
	map_d = _stretch(map_d, map_k)
	mission_d = _stretch(mission_d, map_k)
	clock = 0.12
	day_n = 1
	skill_xp = {}
	_howl_xp_cd = 0.0
	for tk in ["par", "limit"]:
		if mission_d.has(tk):
			mission_d[tk] = float(mission_d[tk]) * WORLD_K / SPD_K
	mapd = map_d
	mission = mission_d
	rank_i = clampi(rank_v, 0, Data.RANKS.size() - 1)
	role = role_v if ROLE_MODS.has(role_v) else "leader"
	var rk: Dictionary = Data.rank(rank_i)
	abil = (rk.abil as Array).duplicate()
	cmds_ok = (rk.cmds as Array).duplicate()
	stage = str(rk.stage)
	W = float(map_d.w)
	H = float(map_d.h)
	TGW = int(W / TCELL)
	TGH = int(H / TCELL)
	FOG_W = TGW
	FOG_H = TGH
	den = map_d.den
	landmark = map_d.landmark
	mud = (map_d.mud as Array).duplicate()
	var ty: Dictionary = Data.MAP_TYPES[map_d.type]
	tint = ty.tint
	relief = float(ty.relief)
	seed_used = int(map_d.seed)
	rng.seed = seed_used * 31 + 5
	hgt = PackedFloat32Array()
	terrain = T.get_map(map_d)
	weather = str(map_d.get("weather", "snow" if terrain.snowy else ""))
	time = 0.0
	var st: Dictionary = _hero_stats()
	hero = {"p": den, "v": Vector2.ZERO, "face": Vector2.RIGHT, "hp": st.hp, "max_hp": st.hp,
		"stam": st.stamina, "max_stam": st.stamina, "down_t": 0.0, "inv": 0.0}
	hunger = float(mission.get("hunger", 70.0))
	command = "rally"
	target_id = -1
	sense_t = 0.0
	sense_cd = 0.0
	kills = 0
	kills_by = {}
	driven_off = 0
	downs = 0
	reached = false
	den_hp = 100.0
	waves_i = 0
	xp = 0
	hold_id = -1
	hold_progress = 0.0
	heir_used = false
	over = false
	outcome = ""
	fail_reason = ""
	rally_t = 0.0
	rally_cd = 0.0
	pounce_cd = 0.0
	jump_t = 0.0
	jump_scale = 1.0
	_jump_cut = false
	_bite_buf = 0.0
	_grace_t = 0.0
	dodges = 0
	primes = 0
	_busy = 0
	_def_t = 0.0
	spent = false
	_wet = false
	jump_kind = ""
	jump_id = -1
	_bite_prev = false
	last_kill_p = Vector2.ZERO
	order_off0 = 0
	sprinting = false
	auto_t = 0.0
	hero_bite_t = 0.0
	trails.clear()
	orders = (mission_d.get("orders", []) as Array).duplicate(true)
	order_i = 0
	order_t = 0.0
	order_kills0 = 0
	order_target = -1
	order_count = 0
	spotted = {}
	howled_t = 0.0
	reported = false
	alpha_yield = false
	scent_t = 0.0
	scent = {"pts": PackedVector2Array(), "kind": "", "to": Vector2.ZERO, "tracks": false}
	alpha_trail = PackedVector2Array()
	sneaking = false
	_scent_cd = 0.0
	guide_scent = bool(mission_d.get("guide", false))
	revealed = PackedByteArray()
	revealed.resize(FOG_W * FOG_H)
	revealed_new.clear()
	revealed_gen += 1
	# The big land's places (2026-12-16): laid out over the built land, with the herds, fish, finds, kills, bushes,
	# posts and rival packs that come with them, added after the map's own (their ids keep their numbers).
	poi = []
	if bool(map_d.get("poi", false)):
		# var gen: Dictionary = Places.generate(terrain, map_d)
		var gen: Dictionary = Places.ready_for(terrain, map_d)   # 2026-12-31: made ahead, kept with the land
		poi = gen.places
		for key in ["herds", "fish", "finds", "carcasses", "berries", "posts", "rivals"]:
			if not map_d.has(key):
				map_d[key] = []
			(map_d[key] as Array).append_array(gen[key])
	plants_eaten = 0
	springs_drunk = 0
	encounters_met = 0
	secrets_found = 0
	marker = Vector2(-1, -1)
	pack.clear()
	var i := 0
	if bool(mission_d.get("free", false)):   # (`free` itself is set further down)
		# One land, one pack (2026-12-22): everyone who has joined so far stays. Sable is not in the Challenger's
		# roster (in the campaign she is the one you face), so a world reloaded at that rank had lost her.
		var all: Array = []
		for ri in rank_i + 1:
			for ro0 in Data.rank(ri).roster:
				if not all.has(ro0):
					all.append(ro0)
		roster = all
	for ro in roster:
		var r: Dictionary = ROLES[ro]
		pack.append({"role": ro, "name": r.name, "p": den + Vector2(-60 - i * 40, 50 + i * 30), "v": Vector2.ZERO,
			"hp": 100.0, "max_hp": 100.0, "stam": r.stamina, "max_stam": r.stamina, "biting": false, "down_t": 0.0})
		i += 1
	herd.clear()
	routes.clear()
	var gi := 0
	var aid := 0
	for hd in map_d.herds:
		var sp: Dictionary = Data.SPECIES[hd.sp]
		for k in int(ceil(float(hd.n) * HERD_K)):
			# Old, young and injured animals are the weak ones (design §5.2).
			var weak: bool = k < int(hd.get("weak", 2))
			var ms: float = float(sp.stam_weak) if weak else float(sp.stam)
			var p: Vector2 = (hd.at as Vector2) + Vector2(rng.randf_range(-260, 260), rng.randf_range(-200, 200))
			herd.append({"id": aid, "g": gi, "sp": hd.sp, "p": terrain.dry_spot(_clamp(p)), "v": Vector2.ZERO,
				"hp": float(sp.hp_weak) if weak else float(sp.hp), "stam": ms, "max_stam": ms,
				"weak": weak, "kick_t": 0.0, "prog": 0.0, "alive": true, "flee": false,
				"wander": rng.randf() * TAU, "home": hd.at})
			aid += 1
		# The herd's leader (2026-12-22): the last healthy one of a herd of big animals, four or more.
		if not bool(sp.get("small", false)) and bool(sp.get("herd", false)) and int(ceil(float(hd.n) * HERD_K)) >= 4 and not herd.is_empty():
			var lead: Dictionary = herd[herd.size() - 1]
			if not bool(lead.weak) and int(lead.g) == gi:
				lead["prime"] = true
				lead.max_stam = float(lead.max_stam) * PRIME_STAM
				lead.stam = lead.max_stam
		if hd.has("route") and (hd.route as Array).size() > 1:
			routes[gi] = {"pts": hd.route, "i": 1, "dir": 1, "home": hd.at, "pid": str(hd.get("pid", ""))}
		gi += 1
	posts.clear()
	for pp in map_d.posts:
		posts.append({"p": terrain.dry_spot(pp), "marked": false})
	rivals.clear()
	_next_rival = 0
	for rg in map_d.rivals:
		for k in int(rg.n):
			var at: Vector2 = (rg.at as Vector2) + Vector2(rng.randf_range(-120, 120), rng.randf_range(-120, 120))
			_spawn_rival(terrain.dry_spot(at), bool(rg.get("boss", false)) and k == 0, "patrol", rg.at)
			if rg.get("alpha", false):
				var ar: Dictionary = rivals.back()
				_make_alpha(ar)
	free = bool(mission_d.get("free", false))
	thirst = 80.0
	drinking = false
	task_id = ""
	fish_caught = 0
	fish.clear()
	for fp in map_d.get("fish", []):
		fish.append({"p": terrain.wet_spot(fp, 0.2), "t": 0.0})
	finds.clear()
	for fd in map_d.get("finds", []):
		finds.append({"id": str(fd.id), "kind": str(fd.kind), "name": str(fd.name), "p": terrain.dry_spot(fd.at), "got": false})
	carcasses.clear()
	caches.clear()
	for cc in map_d.get("carcasses", []):
		carcasses.append({"p": terrain.dry_spot(cc.at), "sp": str(cc.sp), "meat": MEAT})
	berries.clear()
	for bp in map_d.get("berries", []):
		berries.append({"p": terrain.dry_spot(bp), "n": BERRY_N})
	berries_eaten = 0
	scavenged = 0
	eating = false
	in_cave = ""
	regions.clear()
	for rg0 in map_d.get("regions", []):
		# regions.append({"id": str(rg0.id), "name": str(rg0.name), "rect": rg0.rect, "pass": terrain.dry_spot(rg0.pass), "open": false})
		regions.append({"id": str(rg0.id), "name": str(rg0.name), "rect": rg0.rect, "pass": terrain.dry_spot(rg0.pass), "open": false, "gate": str(rg0.get("gate", ""))})
	_build_places(map_d)
	wild = null
	if free and (map_d.has("bears") or map_d.has("people") or map_d.has("den_things")):
		wild = Wild.new()
		wild.setup(self, map_d)
	life = null
	if free and bed != null:
		life = Life.new()
		life.setup(self, map_d)
	if not orders.is_empty():
		_begin_order(pending_events)
	raid_points = (map_d.get("raid", []) as Array).duplicate()
	if raid_points.is_empty():
		var x: float = W - 90.0 if den.x < W / 2.0 else 90.0
		raid_points = [Vector2(x, H * 0.2), Vector2(x, H * 0.5), Vector2(x, H * 0.8)]
	_reveal()

## A map of wolf_pack_data.gd in world px, as start() makes it.
static func stretched(map_d: Dictionary) -> Dictionary:
	return _stretch(map_d, WORLD_K * float(map_d.get("grow", 1.0)))

## A copy of a map / mission dictionary with every position (Vector2, Rect2) and the map size
## multiplied by k. Radii, counts and times stay as they are.
static func _stretch(v, k: float):
	match typeof(v):
		TYPE_VECTOR2:
			return (v as Vector2) * k
		TYPE_RECT2:
			return Rect2((v as Rect2).position * k, (v as Rect2).size * k)
		TYPE_ARRAY:
			var out: Array = []
			for q in v:
				out.append(_stretch(q, k))
			return out
		TYPE_DICTIONARY:
			var d := {}
			for key in v:
				# if (key == "w" or key == "h" or key == "north" or key == "east" or key == "south" or key == "shore") and (typeof(v[key]) == TYPE_INT or typeof(v[key]) == TYPE_FLOAT):
				if (key == "w" or key == "h" or key == "north" or key == "east" or key == "south" or key == "shore" or key == "far") and (typeof(v[key]) == TYPE_INT or typeof(v[key]) == TYPE_FLOAT):
					d[key] = int(float(v[key]) * k)
				else:
					d[key] = _stretch(v[key], k)
			return d
	return v

func is_over() -> bool:
	return over

func has_ability(a: String) -> bool:
	return a in abil

func has_command(c: String) -> bool:
	return c in cmds_ok

## Stage stats, then the hero's own role on top.
func _hero_stats() -> Dictionary:
	var st: Dictionary = (STAGES[stage] as Dictionary).duplicate()
	var rm: Dictionary = ROLE_MODS.get(role, {})
	st.speed = float(st.speed) * float(rm.get("speed", 1.0))
	st.stamina = float(st.stamina) * float(rm.get("stam", 1.0))
	st.bite = float(st.bite) * float(rm.get("bite", 1.0)) * (1.0 + 0.06 * _sk("strength"))
	st.speed = float(st.speed) * (1.0 + 0.015 * _sk("speed"))
	return st

func hero_stats() -> Dictionary:
	return _hero_stats()

## 1..SKILL_MAX. Level L is reached at SKILL_STEP x (L - 1) x L / 2 points.
func skill_level(id: String) -> int:
	var x: float = float(skill_xp.get(id, 0.0))
	var l := 1
	while l < SKILL_MAX and x >= SKILL_STEP * l * (l + 1) / 2.0:
		l += 1
	return l

## 0..1: how far the skill is toward its next level (1 at the top level).
func skill_part(id: String) -> float:
	var l: int = skill_level(id)
	if l >= SKILL_MAX:
		return 1.0
	var a: float = SKILL_STEP * (l - 1) * l / 2.0
	var b: float = SKILL_STEP * l * (l + 1) / 2.0
	return clampf((float(skill_xp.get(id, 0.0)) - a) / (b - a), 0.0, 1.0)

## Levels above the first, as a number for the sums (0 outside the open world).
func _sk(id: String) -> float:
	return float(skill_level(id) - 1) if free else 0.0

func _train(id: String, pts: float, ev: Array) -> void:
	if not free:
		return
	var l0: int = skill_level(id)
	skill_xp[id] = float(skill_xp.get(id, 0.0)) + pts
	var l1: int = skill_level(id)
	if l1 > l0:
		ev.append(["skill", id, l1])

## The Rested bonus from a good sleep (2026-12-17): 0 = none.
func rested() -> float:
	return bed.rest_k() if bed != null else 0.0

func is_night() -> bool:
	return free and clock >= NIGHT_FROM and clock < NIGHT_TO

func _day(delta: float, ev: Array) -> void:
	var was: bool = is_night()
	clock = fposmod(clock + delta / DAY_LEN, 1.0)
	_tide(ev)
	_howl_xp_cd = maxf(0.0, _howl_xp_cd - delta)
	var now: bool = is_night()
	if now and not was:
		ev.append(["night"])
	elif was and not now:
		day_n += 1
		ev.append(["dawn", day_n])
		_restock()
		if bed != null:
			bed.dawn()
		if wild != null:
			wild.dawn()
		if life != null:
			life.dawn(ev)

## Where the tide stands at an hour of the day clock.
static func tide_at(c: float) -> float:
	return -cos(TAU * 2.0 * (c - TIDE_LOW_AT))

## The sea follows the clock. Events: ["tide", "low"] at low water (it starts to come in), ["tide", "high"].
func _tide(ev: Array) -> void:
	if terrain == null or not ("shore_rows" in terrain) or int(terrain.shore_rows) <= 0 or terrain.frozen:
		return
	tide = tide_at(clock)
	terrain.tide = tide
	terrain.tide_on = true
	var dir: int = 1 if tide_at(clock + 0.002) > tide else -1
	if dir != tide_dir:
		if tide_dir != 0:
			ev.append(["tide", "low" if dir > 0 else "high"])
		tide_dir = dir

## Speed factor of the ground for a herd animal: a swimmer ("swims") keeps that much of its speed in water.
func prey_ground(sp: Dictionary, p: Vector2) -> float:
	var k: float = float(sp.get("swims", 0.0))
	if k > 0.0 and terrain != null and not terrain.frozen and terrain.water_at(p) > 0.06:
		return k
	return ground_speed(p)

## An animal that does not swim walks up the beach out of a rising sea (crabs keep to the water's edge).
func _tide_push(e: Dictionary, sp: Dictionary) -> Vector2:
	if terrain == null or not bool(terrain.tide_on) or float(sp.get("swims", 0.0)) > 0.0:
		return Vector2.ZERO
	if not terrain.tidal(e.p) or float(terrain.sea_depth(e.p)) < 0.14:
		return Vector2.ZERO
	return -(terrain.seaward(e.p) as Vector2) * 90.0

func animal(id: int) -> Dictionary:
	for e in herd:
		if e.id == id:
			return e
	return {}

## Older name from the slice (the herd is not only elk now).
func elk(id: int) -> Dictionary:
	return animal(id)

## Bog, or shallow / deep water that is not ice (older maps kept `mud` rectangles).
func in_mud(p: Vector2) -> bool:
	for r in mud:
		if (r as Rect2).has_point(p):
			return true
	return terrain != null and not terrain.frozen and terrain.water_at(p) > 0.06

## On ice: a frozen river or lake (slippery: the speed eases in and out slowly).
func on_ice(p: Vector2) -> bool:
	return terrain != null and terrain.frozen and terrain.water_at(p) > 0.06

## Speed factor of the ground: dry 1, wading WADE, swimming SWIM, deep snow off the trail.
func ground_speed(p: Vector2) -> float:
	if terrain == null:
		return 1.0
	for r in mud:
		if (r as Rect2).has_point(p):
			return 0.85
	var w: float = terrain.water_at(p)
	if w > 0.06:
		if terrain.frozen:
			return 0.97
		return SWIM if w > 0.45 else WADE
	if (terrain.snowy or terrain.snow_at(p) > 0.5) and terrain.trail_at(p) < 0.35:
		return DEEP_SNOW
	return 1.0

## Ground height 0..1 at a world point.
func height_at(p: Vector2) -> float:
	return terrain.height_at(p) if terrain != null else 0.0

## Speed factor for moving along dir at p: uphill slows, downhill helps a little.
func slope_mult(p: Vector2, dir: Vector2) -> float:
	if terrain == null or dir.length() < 0.01:
		return 1.0
	var c: float = terrain.climb(p, p + dir.normalized() * T.CELL)
	return clampf(1.0 - c * UPHILL * SLOPE_K, SLOPE_MIN, SLOPE_MAX)

## Moves p by v*dt over the ground. Cliffs (going up) stop prey; wolves scramble up slowly
## (no wolf gets stuck in a hollow). A blocked move slides along the cliff.
## Howl Point is a rock: whoever would step into it slides round it (owner 2026-12-13: "a rock that we can walk thru").
func _round_rock(p: Vector2) -> Vector2:
	var d: Vector2 = p - landmark
	if d.length() >= LANDMARK_R:
		return p
	return landmark + (d.normalized() if d.length() > 0.01 else Vector2.RIGHT) * LANDMARK_R

func _move(p: Vector2, v: Vector2, delta: float, can_climb: bool) -> Vector2:
	var np := _round_rock(_move_free(p, v, delta, can_climb))
	if not hollows.is_empty() and p == (hero.p as Vector2):
		np = _hollow_walls(p, np)
	if regions.is_empty():
		return np
	return _gate(p, np, p == (hero.p as Vector2))

func _move_free(p: Vector2, v: Vector2, delta: float, can_climb: bool) -> Vector2:
	var np := _clamp(p + v * delta)
	if terrain == null:
		return np
	var c: float = terrain.climb(p, np)
	if c <= T.CLIFF_SLOPE:
		return np
	# The great mountain's flanks are sheer (2026-12-16): no scrambling there, only its spiral trail goes up.
	if can_climb and terrain.sheer_at(np) < 0.5:
		return _clamp(p + v * delta * 0.6)   # wolves scramble up (0.3 until 2026-12-13)
	for alt in [Vector2(v.x, 0.0), Vector2(0.0, v.y)]:
		var ap := _clamp(p + alt * delta)
		if terrain.climb(p, ap) <= T.CLIFF_SLOPE:
			return ap
	return p

## The animal the pack goes for: the nearest to `from`, weak ones count as closer.
func pick_target(from: Vector2, reach: float = 700.0) -> int:
	var best := -1
	var bs := 1e9
	for e in herd:
		if not e.alive:
			continue
		# Rabbits are a lone pup's meal: the pack does not hunt them, and only a pup's nose follows them.
		if bool((Data.SPECIES[e.sp] as Dictionary).get("small", false)) and (role != "pup" or from != (hero.p as Vector2)):
			continue
		var d: float = e.p.distance_to(from)
		if d > reach:
			continue
		var score: float = d * (0.45 if e.weak else 1.0)
		if score < bs:
			bs = score
			best = e.id
	return best

## The player's order (only commands the rank has earned). Returns true when taken.
func set_command(c: String) -> bool:
	if not c in COMMANDS or not has_command(c):
		return false
	_apply_command(c)
	return true

func _apply_command(c: String) -> void:
	command = c
	if c in ["drive", "flank", "strike"]:
		target_id = pick_target(hero.p)
	# A Rallying Howl: every tap on Rally while the howl is ready heals and quickens the pack.
	if c == "rally" and has_ability("rally_howl") and rally_cd <= 0.0:
		rally_t = 6.0 + 0.5 * _sk("pack")
		rally_cd = 25.0
		for w in pack:
			w.hp = minf(w.max_hp, w.hp + w.max_hp * 0.15)
		pending_events.append(["rally_howl"])

var pending_events: Array = []

func _sense_time() -> float:
	var t: float = SENSE_TIME if has_ability("far_sense") else SENSE_SHORT
	if has_ability("wisdom"):
		t *= 1.25
	return t * float((ROLE_MODS[role] as Dictionary).get("sense_t", 1.0))

func sense() -> bool:
	if over:
		return false
	sense_t = _sense_time()
	scent_t = sense_t + SCENT_SHOW
	_scent_cd = 0.0
	var cd: float = SENSE_COOLDOWN * (0.7 if has_ability("wisdom") else 1.0) * float((ROLE_MODS[role] as Dictionary).get("sense_cd", 1.0))
	sense_cd = 0.0 * cd   # was cd + sense_t
	return true

## inp: move (Vector2, length <= 1), sprint (bool), bite (bool held).
## Events: ["bite", pos], ["kick", pos], ["kill", pos], ["alarm"], ["down"], ["wolf_down", name],
## ["pounce", pos], ["rally_howl"], ["post", pos], ["rival_off", pos], ["wave", n], ["reached"],
## ["win"], ["fail", reason], ["fed"].
func step(delta: float, inp: Dictionary) -> Array:
	var ev: Array = pending_events
	pending_events = []
	if over:
		return ev
	time += delta
	sense_t = maxf(0.0, sense_t - delta)
	sense_cd = maxf(0.0, sense_cd - delta)
	rally_t = maxf(0.0, rally_t - delta)
	rally_cd = maxf(0.0, rally_cd - delta)
	pounce_cd = maxf(0.0, pounce_cd - delta)
	hero_bite_t = maxf(0.0, hero_bite_t - delta)
	# Cold country (the open world's snow, 2026-12-16): a night or a blizzard out in the snow burns food twice as fast.
	var cold := 1.0
	if free and terrain != null and float(terrain.snow_at(hero.p)) > 0.5 and (is_night() or weather == "blizzard") and in_cave == "":
		cold = 2.0
	hunger = maxf(0.0, hunger - 0.35 * cold * delta * SPD_K / WORLD_K * (1.0 - 0.5 * rested()))
	howled_t = maxf(0.0, howled_t - delta)
	_gate_t = maxf(0.0, _gate_t - delta)
	# A fed and watered wolf mends slowly: 1 health every 5 s while hunger (and, in the open land, thirst) is
	# over half (owner 2026-12-13).
	if hunger > 50.0 and (not free or thirst > 50.0) and float(hero.hp) > 0.0 and float(hero.hp) < float(hero.max_hp) and float(hero.get("down_t", 0.0)) <= 0.0:
		hero.hp = minf(float(hero.max_hp), float(hero.hp) + delta / HEAL_EVERY)
	_fish_cd = maxf(0.0, _fish_cd - delta)
	for fs in fish:
		fs.t = maxf(0.0, float(fs.t) - delta)
	if free:
		_thirst(delta, ev)
		_day(delta, ev)
	_auto_command(delta)
	_orders(delta, ev)
	_waves(ev)
	_hero(delta, inp, ev)
	_pack(delta, ev)
	_herd(delta, ev)
	_migrate(delta)
	_rivals(delta, ev)
	if wild != null:
		wild.step(delta, ev)
		_den_rest(delta)
	if bed != null:
		bed.step(delta, ev)
	if life != null:
		life.step(delta, ev)
	_caches_step(delta, ev)
	_spot_check(ev)
	_scent(delta)
	_posts(ev)
	_extras(delta, ev)
	_reveal()
	_check(ev)
	return ev

func _regen_mult() -> float:
	var m: float = 1.15 if hunger > 85.0 else (0.5 if hunger <= 0.0 else 1.0)
	if free and thirst <= 0.0:
		m *= 0.5
	return m

## Thirst (owner 2026-12-13: "drinking water for thirst"): it runs down in about eight minutes, faster on a
## sprint; standing still in water fills it. A dry wolf gets its energy back at half speed.
func _thirst(delta: float, ev: Array) -> void:
	thirst = maxf(0.0, thirst - delta * (0.32 if sprinting else 0.2) * (1.0 - 0.5 * rested()))
	var now: bool = hero.down_t <= 0.0 and terrain != null and terrain.water_at(hero.p) > 0.06 and (hero.v as Vector2).length() < 90.0 and thirst < 99.5
	# The sea is salt (2026-12-28): standing in it does not quench. Said once each time the wolf tries.
	if now and terrain.is_sea(hero.p):
		now = false
		if not _salt_was and thirst < 80.0:
			ev.append(["salt", hero.p])
		_salt_was = true
	elif (hero.v as Vector2).length() >= 90.0 or terrain == null or terrain.water_at(hero.p) <= 0.06:
		_salt_was = false
	if now:
		thirst = minf(100.0, thirst + 30.0 * delta)
		if not drinking:
			ev.append(["drink", hero.p])
	drinking = now
	# A spring (2026-12-16): clear water to drink without wading in, quickly, and it mends a little.
	var at_spring := false
	if hero.down_t <= 0.0:
		for pl in places:
			if str(pl.kind) == "spring" and (pl.p as Vector2).distance_to(hero.p) < SPRING_R:
				at_spring = true
				break
	if at_spring:
		thirst = minf(100.0, thirst + 45.0 * delta)
		hero.hp = minf(float(hero.max_hp), float(hero.hp) + 1.5 * delta)
		if not _spring_was and thirst < 99.0:
			springs_drunk += 1
			ev.append(["spring", hero.p])
	_spring_was = at_spring

## A closed region lets nobody in (prey that lives there stays in). Marking its pass opens it.
func _gate(from: Vector2, to: Vector2, is_hero: bool) -> Vector2:
	for rg in regions:
		if not rg.open and (rg.rect as Rect2).has_point(to) and not (rg.rect as Rect2).has_point(from):
			if is_hero and _gate_t <= 0.0:
				_gate_t = 4.0
				# pending_events.append(["gate", rg.name])
				pending_events.append(["gate", rg.name, str(rg.get("gate", ""))])   # (2026-12-29: a land may say why)
			return from
	return to

func region(id: String) -> Dictionary:
	for rg in regions:
		if rg.id == id:
			return rg
	return {}

func open_region(id: String) -> void:
	var rg: Dictionary = region(id)
	if not rg.is_empty():
		rg.open = true

## The id of the closed-off land p lies in ("" = the old valley).
func region_at(p: Vector2) -> String:
	for rg in regions:
		if (rg.rect as Rect2).has_point(p):
			return str(rg.id)
	return ""

## The migrating herds walk on by day (they rest at night with everyone else), and every 0.5 s each animal's home
## is set to where its herd has got to, so the herd drifts along behind it and a chase never loses it for good.
func _migrate(delta: float) -> void:
	if routes.is_empty() or not free:
		return
	if not is_night():
		for g in routes:
			var r: Dictionary = routes[g]
			var pts: Array = r.pts
			var goal: Vector2 = pts[int(r.i)]
			var h: Vector2 = r.home
			if h.distance_to(goal) < 60.0:
				var ni: int = int(r.i) + int(r.dir)
				if ni < 0 or ni >= pts.size():
					r.dir = -int(r.dir)
					ni = int(r.i) + int(r.dir)
				r.i = ni
				goal = pts[ni]
			r.home = h.move_toward(goal, MIGRATE_SPD * delta)
	_route_t -= delta
	if _route_t > 0.0:
		return
	_route_t = 0.5
	for e in herd:
		if routes.has(int(e.g)):
			e.home = routes[int(e.g)].home

## Where a migrating herd is now (its place id), or (-1, -1).
func route_of(pid: String) -> Dictionary:
	for g in routes:
		if str(routes[g].pid) == pid:
			return routes[g]
	return {}

## The den mends a resting wolf, the better the more things it holds (2026-12-16: the den's things).
func _den_rest(delta: float) -> void:
	if wild == null or wild.things_home <= 0 or hero.down_t > 0.0:
		return
	if (hero.p as Vector2).distance_to(den) < 330.0 and (hero.v as Vector2).length() < 120.0:
		var k: float = 0.4 * float(wild.things_home)
		hero.hp = minf(float(hero.max_hp), float(hero.hp) + k * delta)
		hero.stam = minf(float(hero.max_stam), float(hero.stam) + STAM_REGEN * 0.15 * float(wild.things_home) * delta)

## Sable's task: its stages become the orders. The engine stretches the places like a mission's.
func set_task(t: Dictionary) -> void:
	if t.is_empty():
		return
	task_id = str(t.id)
	orders = (_stretch(t.orders, map_k) as Array).duplicate(true)
	order_i = 0
	order_count = 0
	_begin_order(pending_events)

## The wolf grows up without leaving the land: new abilities, a bigger body, and the wolves of its new rank
## join at the den.
func set_rank(r: int) -> void:
	rank_i = clampi(r, 0, Data.RANKS.size() - 1)
	var rk: Dictionary = Data.rank(rank_i)
	abil = (rk.abil as Array).duplicate()
	cmds_ok = (rk.cmds as Array).duplicate()
	stage = str(rk.stage)
	role = Data.campaign_role(rank_i)
	var st: Dictionary = _hero_stats()
	hero.max_hp = st.hp
	hero.max_stam = st.stamina
	hero.hp = minf(float(hero.hp), float(st.hp))
	hero.stam = minf(float(hero.stam), float(st.stamina))
	var have := {}
	for w in pack:
		if bool(w.get("story", true)):   # a recruit or a grown pup with the same job does not stand in for Dart or Boulder
			have[w.role] = true
	var i := pack.size()
	for ro in rk.roster:
		if have.has(ro):
			continue
		var rr: Dictionary = ROLES[ro]
		pack.append({"role": ro, "name": rr.name, "p": den + Vector2(-60 - i * 40, 50 + i * 30), "v": Vector2.ZERO,
			"hp": 100.0, "max_hp": 100.0, "stam": rr.stamina, "max_stam": rr.stamina, "biting": false, "down_t": 0.0})
		i += 1

## Sable is close enough to speak to, and has nothing running.
## A place: `found` = the wolf has been there; `seen` = it is on the map (found, or shown by a view, an encounter,
## a new land opening). Undiscovered places are on neither the map nor the compass (owner 2026-12-16).
func _place(id: String, kind: String, name: String, at: Vector2, r: float, found: bool = false) -> void:
	places.append({"id": id, "kind": kind, "name": name, "p": at, "r": r, "found": found, "seen": found,
		"tier": str(KIND_TIER.get(kind, "minor")), "hidden": kind == "cave", "view": 0.0, "n": -1, "used": false})

func _build_places(map_d: Dictionary) -> void:
	places.clear()
	_place("den", "den", "The Den", den, 0.0, true)   # home is known from the start
	_place("howl", "howl", "Howl Point", landmark, 0.0)
	for i in terrain.lakes.size():
		var lk: Dictionary = terrain.lakes[i]
		_place("lake%d" % i, "water", "Watering Hole", lk.c, maxf(float(lk.r.x), float(lk.r.y)))
	for i in terrain.falls.size():
		_place("fall%d" % i, "fall", "Waterfall", terrain.falls[i], 0.0)
	for i in fish.size():
		_place("fish%d" % i, "fish", "Fishing Pool", fish[i].p, 0.0)
	for rg in regions:
		_place("pass_" + str(rg.id), "pass", str(rg.name), rg.pass, 0.0)
	for cv in map_d.get("caves", []):
		_place("cave_" + str(cv.id), "cave", str(cv.name), terrain.dry_spot(cv.at), 0.0)
	# Food spots are places too: once seen they are on the map and the compass.
	for i in carcasses.size():
		_place("kill%d" % i, "carcass", "Old Kill", carcasses[i].p, 0.0)
	for i in berries.size():
		_place("berry%d" % i, "berries", "Berry Bush", berries[i].p, 0.0)
	# People's places and bear dens (2026-12-16).
	for st in map_d.get("sites", []):
		_place("site_" + str(st.id), str(st.kind), str(st.name), terrain.dry_spot(st.at), 0.0)
	var bk := 0
	for bd in map_d.get("bears", []):
		_place("bear%d" % bk, "bear", "Bear Den", terrain.dry_spot(bd.den), 0.0)
		bk += 1
	var k := 0
	for rv in map_d.rivals:
		if free:   # in a mission the rivals are the surprise; in the open land their den is a place
			# (a generated rival pack's den is its own place, with its own name)
			var own := false
			for gp in poi:
				if str(gp.kind) == "danger" and (gp.p as Vector2).distance_to(rv.at) < 10.0:
					own = true
			if not own:
				_place("rival%d" % k, "danger", "Rival Den", terrain.dry_spot(rv.at), 0.0)
		k += 1
	for gp in poi:
		var d: Dictionary = (gp as Dictionary).duplicate()
		d.p = terrain.dry_spot(d.p) if str(d.kind) != "peak" and str(d.kind) != "trailhead" else d.p
		d.found = false
		d.seen = false
		d.used = false
		places.append(d)
	_build_hollows()

## Den hollows (2026-12-16, owner: "den interiors"): on the big land the home den, every old den and every hidden
## cave is a chamber in a rock mound with one mouth. Its wall stops the player's wolf (not the pack: they would
## stick on it); inside, the 3D world lifts the roof off so you see in. {c, r_in, r_out, mouth (angle), mw, kind}.
const HOLLOW_R := [190.0, 300.0]
var hollows: Array = []
var bed = null                     # wolf_pack_bed.gd on the big land: bedding, the den's bed, sleep, the den's food (2026-12-17)

func _build_hollows() -> void:
	hollows.clear()
	if poi.is_empty():
		return
	var to_lm: Vector2 = landmark - den
	hollows.append({"c": den, "r_in": HOLLOW_R[0], "r_out": HOLLOW_R[1], "mouth": to_lm.angle(), "mw": 1.0, "kind": "den", "id": "den"})
	var hr := RandomNumberGenerator.new()
	hr.seed = seed_used * 31 + 5
	bed = Bed.new()
	bed.setup(self)
	for pl in places:
		# old dens, and the big land's hidden caves (ids cave0, cave1...; the map's own caves, "cave_<id>", have their own rocks)
		if str(pl.kind) == "oldden" or (str(pl.kind) == "cave" and not str(pl.id).begins_with("cave_")):
			hollows.append({"c": pl.p, "r_in": HOLLOW_R[0], "r_out": HOLLOW_R[1], "mouth": hr.randf() * TAU, "mw": 1.0, "kind": str(pl.kind), "id": str(pl.id)})

## The hollow the point is inside of (its chamber), or {}.
func hollow_at(p: Vector2) -> Dictionary:
	for h in hollows:
		if p.distance_to(h.c) < float(h.r_in):
			return h
	return {}

## The player's wolf slides along a hollow's wall; only its mouth lets it in or out.
func _hollow_walls(p: Vector2, np: Vector2) -> Vector2:
	for h in hollows:
		var c: Vector2 = h.c
		var d: Vector2 = np - c
		var l: float = d.length()
		var ri: float = h.r_in
		var ro: float = h.r_out
		if l <= ri or l >= ro or l < 0.01:
			continue
		if absf(angle_difference(float(h.mouth), d.angle())) < float(h.mw) * 0.5:
			continue
		var was_in: bool = (p - c).length() < (ri + ro) * 0.5
		return c + d / l * ((ri - 2.0) if was_in else (ro + 2.0))
	return np

func _routes_save() -> Dictionary:
	var out := {}
	for g in routes:
		var r: Dictionary = routes[g]
		out[str(g)] = [int(r.i), int(r.dir), (r.home as Vector2).x / map_k, (r.home as Vector2).y / map_k]
	return out

func _found_ids() -> Array:
	var out: Array = []
	for pl in places:
		if pl.found:
			out.append(pl.id)
	return out

func places_found() -> int:
	return _found_ids().size()

func sable_near() -> bool:
	if not free or task_id != "":
		return false
	var a: Dictionary = alpha()
	return not a.is_empty() and (a.p as Vector2).distance_to(hero.p) < 330.0

## When the hero is not the leader, a packmate (Sable) calls the hunt: Drive while the
## prey is fresh, Flank as it tires, Strike when it can be held, Guard against rivals.
func _auto_command(delta: float) -> void:
	if role == "leader":   # (was: and orders.is_empty(); an alpha's missions have stages now, the calls stay the player's)
		return
	auto_t -= delta
	if auto_t > 0.0:
		return
	auto_t = 1.2
	var rv: Dictionary = _nearest_rival(hero.p, 600.0)
	if not rv.is_empty() and not bool(rv.get("alpha", false)):
		_auto_set("guard")
		return
	if not orders.is_empty() and order_i < orders.size():
		match str(orders[order_i].k):
			"go", "report", "den", "howlpoint", "mark", "feed", "pass", "drink", "sense", "fish", "summit", "howlat", "markin", "sleep", "plant", "spring", "places":
				_auto_set("rally")
				return
			"rivals":
				_auto_set("guard")
				return
			"hold":
				_auto_set("hold")
				return
			"spot", "spotsp":
				_auto_set("scout")
				return
			"flank", "cut":
				target_id = order_target
				_auto_set("flank")
				return
	if target_id != -1:
		var cur: Dictionary = animal(target_id)
		if cur.is_empty() or not cur.alive or cur.p.distance_to(hero.p) > 1000.0:
			target_id = -1
	if target_id == -1:
		target_id = pick_target(hero.p, 900.0)
	if target_id == -1:
		_auto_set("rally")
		return
	var t: Dictionary = animal(target_id)
	var f: float = t.stam / t.max_stam
	if f > 0.7:
		_auto_set("drive")
	elif f > TIRED_AT + 0.1:
		_auto_set("flank")
	else:
		_auto_set("strike")

func _auto_set(c: String) -> void:
	if command != c:
		var keep := target_id
		command = c
		target_id = keep

func _hero(delta: float, inp: Dictionary, ev: Array) -> void:
	var h: Dictionary = hero
	h.inv = maxf(0.0, float(h.inv) - delta)
	if h.down_t > 0.0:
		h.down_t -= delta
		if h.down_t <= 0.0:
			# Rest at the den: the checkpoint (design §8).
			h.p = den
			h.hp = h.max_hp
			h.stam = h.max_stam
			hold_id = -1
			hold_progress = 0.0
		sneaking = false
		return
	var press_now: bool = bool(inp.get("bite", false))
	if press_now and not _bite_prev and jump_t > 0.0:
		_bite_buf = BITE_BUFFER          # pressed in the air: kept for the landing
	else:
		_bite_buf = maxf(0.0, _bite_buf - delta)
	h["land_t"] = float(h.get("land_t", 9.0)) + delta
	if jump_t > 0.0 and jump_kind != "hop":
		_leap(delta, ev)
		_bite_prev = bool(inp.get("bite", false))
		if jump_t <= 0.0 and jump_kind != "hop":
			_landed(ev)
		return
	# jump_t = maxf(0.0, jump_t - delta)
	var was_air: bool = jump_t > 0.0
	if was_air and not press_now:
		_jump_cut = true                 # let go early: a short hop
	jump_t = maxf(0.0, jump_t - delta * (1.0 + (JUMP_CUT_FALL if _jump_cut else 0.0)))
	if _jump_cut:
		jump_scale = move_toward(jump_scale, JUMP_SHORT, delta * 4.0)
	var landed_now: bool = was_air and jump_t <= 0.0
	if landed_now:
		_landed(ev)
	var st: Dictionary = _hero_stats()
	var mv: Vector2 = (inp.get("move", Vector2.ZERO) as Vector2).limit_length(1.0)
	if h.stam <= 0.5:
		if not spent:
			ev.append(["spent"])
		spent = true
	elif h.stam >= h.max_stam * SPENT_UNTIL:
		spent = false
	var sprint: bool = bool(inp.get("sprint", false)) and has_ability("sprint") and h.stam > 1.0 and mv.length() > 0.5 and not spent
	sprinting = sprint
	# Sneak: belly low and slow. Prey notices a sneaking pack only from very close; a sprint ends it.
	sneaking = bool(inp.get("sneak", false)) and not sprint and hold_id == -1
	var spd: float = TROT * st.speed * mv.length() * (SPRINT_MULT if sprint else 1.0) * (SNEAK_SPEED if sneaking else 1.0)
	if jump_t > 0.0:
		spd = maxf(spd, TROT * st.speed) * JUMP_HOP * (1.0 + 0.03 * _sk("agility"))   # in the air: no mud, no hill
		if mv.length() < 0.05:
			mv = h.face
	else:
		spd *= ground_speed(h.p)
		spd *= slope_mult(h.p, mv)
		if spent:
			spd *= SPENT_SPEED
	# Into the water: a splash.
	var wet: bool = terrain != null and not terrain.frozen and terrain.water_at(h.p) > 0.06
	if wet != _wet and jump_t <= 0.0:
		_wet = wet
		if mv.length() > 0.05:
			ev.append(["splash", h.p])
	if hold_id != -1:
		spd *= 0.15
	if sprint:
		h.stam = maxf(0.0, h.stam - SPRINT_COST * (1.0 - 0.5 * rested()) * delta)
		_train("speed", delta, ev)
	else:
		h.stam = minf(h.max_stam, h.stam + STAM_REGEN * _regen_mult() * (1.0 + rested()) * delta)
	if mv.length() > 0.05:
		h.face = mv.normalized()
	# On ice the paws slide: the speed eases in and out slowly.
	# var grip: float = 2.6 if on_ice(h.p) else 8.0
	# h.v = (h.v as Vector2).lerp(mv.normalized() * spd if mv.length() > 0.05 else Vector2.ZERO, minf(1.0, delta * grip))
	# 2026-12-22: not one rate for everything. It gathers speed a little slower than it sheds it, and plants
	# its paws to reverse; on ice everything still slides.
	var want_v: Vector2 = mv.normalized() * spd if mv.length() > 0.05 else Vector2.ZERO
	var old_v: Vector2 = h.v
	var grip: float = 2.6
	if not on_ice(h.p):
		if want_v == Vector2.ZERO:
			grip = GRIP_STOP
		elif old_v.dot(want_v) < 0.0:
			grip = GRIP_TURN
		elif want_v.length() > old_v.length() + 1.0:
			grip = GRIP_GO
		else:
			grip = GRIP_EASE
	h.v = old_v.lerp(want_v, minf(1.0, delta * grip))
	# How hard it is turning, -1..1 (old heading x new heading): the 3D wolf leans into it.
	var lean_to := 0.0
	var new_v: Vector2 = h.v
	if old_v.length() > 60.0 and new_v.length() > 60.0 and delta > 0.0:
		lean_to = clampf(old_v.normalized().cross(new_v.normalized()) / delta * 0.22 * minf(1.0, new_v.length() / (TROT * 1.2)), -1.0, 1.0)
	h["lean"] = lerpf(float(h.get("lean", 0.0)), lean_to, minf(1.0, delta * 7.0))
	h.p = _move(h.p, h.v, delta, true)
	# The chaser role wears prey down just by running them: the hero does it too.
	if role == "chaser":
		for e in herd:
			if e.alive and e.flee and e.p.distance_to(h.p) < 170.0:
				e.stam = maxf(0.0, e.stam - 9.0 * delta * (1.4 if sprint else 1.0))
	# The animal in the jaws' reach is remembered for a blink after it slips out of it.
	if hold_id == -1:
		var gid := bite_target()
		if gid != -1:
			_grace_id = gid
			_grace_t = BITE_GRACE
		else:
			_grace_t = maxf(0.0, _grace_t - delta)
	if landed_now and _bite_buf > 0.0 and not press_now:
		_bite_buf = 0.0
		_bite_prev = false
		_bite(delta, true, ev)           # the press made in the air happens now
	else:
		_bite(delta, press_now, ev)

## The hero's paws are back on the ground.
func _landed(ev: Array) -> void:
	hero["land_t"] = 0.0
	ev.append(["land", hero.p, jump_scale, jump_kind])
	jump_scale = 1.0
	_jump_cut = false

## A blow that should be felt: where, which way it pushes, how heavy (0..1), and who took it
## ("prey" | "rival" | "hero" | "kill"). The game answers with a shake, a held frame and a puff.
func _hit(ev: Array, at: Vector2, from: Vector2, weight: float, who: String = "prey") -> void:
	ev.append(["hit", at, (at - from).normalized(), clampf(weight, 0.0, 1.0), who])

## A rival that is bitten flinches: it cannot act for a moment, and a wind-up is broken off.
func _stagger(r: Dictionary) -> void:
	r["stun_t"] = 0.28
	if str(r.get("st", "")) == "windup":
		_busy = maxi(0, _busy - 1)
		r["st"] = "recover"
		r["st_t"] = 0.5
		r["tele"] = 0.0

## The animal a Bite goes for (owner 2026-12-13: "how do we determine which animal to bite?"): the nearest one
## within reach; the one the wolf faces, a weak one and a tired one count as a little closer. The game rings it.
func bite_target(reach: float = BITE_REACH) -> int:
	if hold_id != -1:
		return hold_id
	var best := -1
	var bs := 1e9
	for e in herd:
		if not e.alive:
			continue
		var to: Vector2 = (e.p as Vector2) - (hero.p as Vector2)
		var d: float = to.length()
		if d > reach:
			continue
		var score: float = d * (0.75 if e.weak else 1.0) * (0.8 if e.stam <= e.max_stam * TIRED_AT else 1.0)
		if d > 1.0:
			score *= 1.0 - 0.25 * (hero.face as Vector2).dot(to / d)
		if score < bs:
			bs = score
			best = e.id
	return best

func _bite(delta: float, pressed: bool, ev: Array) -> void:
	var h: Dictionary = hero
	if not pressed:
		hold_id = -1
		hold_progress = 0.0
		_bite_prev = false
		return
	var power: float = float(_hero_stats().bite)
	var edge: bool = not _bite_prev
	_bite_prev = true
	if hold_id == -1:
		# Fishing: a fresh Bite in the ripples of a pool. Fish are quick: about two tries in three land one.
		if edge and _fish_cd <= 0.0 and terrain != null and terrain.water_at(h.p) > 0.06:
			for fs in fish:
				if float(fs.t) <= 0.0 and (fs.p as Vector2).distance_to(h.p) < 210.0:
					_fish_cd = 1.0
					if rng.randf() < 0.65:
						fs.t = 40.0
						fish_caught += 1
						kills_by["fish"] = int(kills_by.get("fish", 0)) + 1
						hunger = minf(100.0, hunger + 12.0)
						xp += 5
						ev.append(["fish", fs.p])
						_train("strength", 3.0, ev)
					else:
						ev.append(["fish_miss", fs.p])
					return
		var bid := bite_target()
		if bid == -1 and edge and _grace_t > 0.0:
			var ge: Dictionary = animal(_grace_id)
			if not ge.is_empty() and bool(ge.alive) and (ge.p as Vector2).distance_to(h.p) < BITE_REACH * 1.3:
				bid = _grace_id
		if bid == -1 and edge and _bury(ev):
			return
		if bid == -1 and edge and bed != null and bed.bite(ev):
			return
		if bid == -1 and edge and _eat_berries(ev):
			return
		if bid != -1:
			var e: Dictionary = animal(bid)
			var sp: Dictionary = Data.SPECIES[e.sp]
			if bool(sp.get("small", false)):
				ev.append(["bite", e.p])
				_kill(e, ev)
				return
			# Ambush: a bite out of a sneak, on an animal that has not noticed, takes most of its wind.
			if sneaking and not bool(e.flee):
				e.stam = maxf(0.0, e.stam - e.max_stam * 0.6)
				ev.append(["pounce", e.p])
				ev.append(["ambush", e.p])
			if e.stam <= e.max_stam * TIRED_AT:
				hold_id = e.id
				hold_progress = float(e.prog)   # a re-grab carries on where the last hold broke
				e.kick_t = 2.2
				ev.append(["bite", e.p])
				_hit(ev, e.p, h.p, 0.5)
			elif e.kick_t <= 0.0:
				# A nip at a fresh animal only costs it stamina, and it may kick back.
				e.stam = maxf(0.0, e.stam - 6.0)
				e.kick_t = 1.2
				ev.append(["bite", e.p])
				e.v = (e.v as Vector2) + ((e.p as Vector2) - (h.p as Vector2)).normalized() * 140.0   # it is shoved off
				_hit(ev, e.p, h.p, 0.35)
				if rng.randf() < 0.5:
					_hurt_hero(float(sp.kick) * 0.7, e.p, ev)
			return
		# A bear or a farm dog in reach (the open world).
		if wild != null and wild.bite(power, ev):
			return
		# No prey in reach: a bite at a rival wolf.
		if hero_bite_t <= 0.0:
			var rv: Dictionary = _nearest_rival(h.p, 85.0)
			if not rv.is_empty():
				hero_bite_t = 0.55
				# rv.hp -= power
				# rv.v = (rv.p - h.p).normalized() * 160.0
				var open: bool = str(rv.get("st", "")) == "recover"   # caught off balance after its lunge
				rv.hp -= power * (RIVAL_OPEN_K if open else 1.0)
				rv.v = (rv.p - h.p).normalized() * (280.0 if open else 190.0)
				_stagger(rv)
				ev.append(["bite", rv.p])
				_hit(ev, rv.p, h.p, 0.9 if open else 0.6, "rival")
				if open:
					ev.append(["crit", rv.p])
				return
		# Nothing in the jaws' reach. A fresh press jumps: at the animal if one is close-ish, else just a hop.
		if edge and jump_t <= 0.0 and h.stam > 4.0:
			jump_from = h.p
			jump_t = JUMP_TIME
			jump_quiet = sneaking
			var jr: float = JUMP_REACH * (1.0 + 0.05 * _sk("agility"))
			var far := bite_target(jr)
			var rv2: Dictionary = _nearest_rival(h.p, jr)
			_train("agility", 4.0, ev)
			if far != -1:
				jump_kind = "prey"
				jump_id = far
				jump_big = sprinting and has_ability("pounce") and pounce_cd <= 0.0 and h.stam > 18.0
			elif not rv2.is_empty():
				jump_kind = "rival"
				jump_id = int(rv2.id)
			else:
				jump_kind = "hop"
				h.stam = maxf(0.0, h.stam - 3.0)
			jump_scale = 1.0
			_jump_cut = false
			ev.append(["jump", h.p])
		return
	var e2: Dictionary = animal(hold_id)
	if e2.is_empty() or not e2.alive or e2.p.distance_to(h.p) > HOLD_REACH:
		hold_id = -1
		return
	var helpers := 0
	for w in pack:
		if w.biting:
			helpers += 1
	# Each packmate biting speeds the hold up (design §5.5); a bigger bite holds faster.
	var sp2: Dictionary = Data.SPECIES[e2.sp]
	var need: float = float(sp2.hold_weak) if e2.weak else float(sp2.hold)
	var prime2: bool = bool(e2.get("prime", false))
	if prime2:
		need *= PRIME_HOLD
	var mult: float = clampf(power / 12.0, 0.6, 1.5)
	hold_progress += delta * (1.0 + 0.7 * helpers) * mult / need
	e2["gain"] = float(e2.get("gain", 0.0)) + delta * (1.0 + 0.7 * helpers) * mult / need   # won since the last kick
	e2.prog = hold_progress
	e2.v = Vector2.ZERO
	# A held healthy animal still kicks; a kick breaks the hold.
	e2.kick_t -= delta
	if e2.kick_t <= 0.0 and not e2.weak:
		e2.kick_t = 2.2
		_hurt_hero(float(sp2.kick) * (PRIME_KICK if prime2 else 1.0), e2.p, ev)
		hold_id = -1
		hold_progress = 0.0
		# e2.prog = maxf(0.0, e2.prog - 0.2)
		# 2026-12-23: a leader's kick takes back at most half of what the hold just won. With the flat 0.2 a wolf
		# alone at a low rank won less than 0.2 between two kicks, so a leader could never be brought down (a
		# simulated chase: 20 holds in 45 s, no kill). Other animals keep the flat 0.2.
		e2.prog = maxf(0.0, e2.prog - (minf(0.2, float(e2.get("gain", 0.0)) * 0.5) if prime2 else 0.2))
		e2["gain"] = 0.0
		return
	if hold_progress >= 1.0:
		_kill(e2, ev)

## 0..1: how high the hero is in a jump (the 3D world lifts the wolf by it).
func jump_h() -> float:
	if jump_t <= 0.0:
		return 0.0
	# return sin(PI * clampf(1.0 - jump_t / JUMP_TIME, 0.0, 1.0))
	# 2026-12-22: up fast, a short hang, and down faster and faster (the even arc looked like floating).
	var k: float = clampf(1.0 - jump_t / JUMP_TIME, 0.0, 1.0)
	var up: float = 1.0 - pow(1.0 - k / JUMP_PEAK, 2.0) if k < JUMP_PEAK else 1.0 - pow((k - JUMP_PEAK) / (1.0 - JUMP_PEAK), 2.0)
	return up * jump_scale

## A leap at an animal or a rival: the hero flies to it, wherever it has run to meanwhile, and lands biting.
func _leap(delta: float, ev: Array) -> void:
	var h: Dictionary = hero
	var tgt: Dictionary = {}
	if jump_kind == "prey":
		tgt = animal(jump_id)
	else:
		for r in rivals:
			if int(r.id) == jump_id and r.alive:
				tgt = r
	if tgt.is_empty() or not bool(tgt.alive):
		jump_kind = "hop"
		return
	jump_t = maxf(0.0, jump_t - delta)
	var dir: Vector2 = ((tgt.p as Vector2) - jump_from).normalized()
	var to: Vector2 = (tgt.p as Vector2) - dir * 55.0
	var k: float = clampf(1.0 - jump_t / JUMP_TIME, 0.0, 1.0)
	h.p = _gate(h.p, _round_rock(_clamp(jump_from.lerp(to, k))), true) if not regions.is_empty() else _round_rock(_clamp(jump_from.lerp(to, k)))
	h.face = dir
	h.v = dir * TROT
	if jump_t > 0.0:
		return
	if jump_kind == "prey" and bool((Data.SPECIES[tgt.sp] as Dictionary).get("small", false)):
		h.stam = maxf(0.0, h.stam - 6.0)
		if bool(tgt.flee) and float(tgt.stam) > float(tgt.max_stam) * 0.5:
			tgt.v = dir.rotated(1.2 if rng.randf() < 0.5 else -1.2) * 500.0   # it darts aside
			ev.append(["miss", tgt.p])
		else:
			ev.append(["pounce", tgt.p])
			_kill(tgt, ev)
		return
	if jump_kind == "prey":
		var cut: float = 0.15
		if jump_big:
			cut = 0.4
			pounce_cd = 8.0
		if jump_quiet and not bool(tgt.flee):
			_train("sneak", 8.0, ev)
			cut = 0.6
			ev.append(["ambush", tgt.p])
		h.stam = maxf(0.0, h.stam - (18.0 if jump_big else 6.0))
		tgt.stam = maxf(0.0, float(tgt.stam) - float(tgt.max_stam) * cut)
		tgt.kick_t = 1.0
		tgt.v = (tgt.v as Vector2) + dir * (260.0 if jump_big else 150.0)
		ev.append(["pounce", tgt.p])
		_hit(ev, tgt.p, jump_from, 1.0 if jump_big else 0.7)
	else:
		h.stam = maxf(0.0, h.stam - 6.0)
		hero_bite_t = 0.55
		# tgt.hp -= float(_hero_stats().bite) * 1.2
		var open2: bool = str(tgt.get("st", "")) == "recover"
		tgt.hp -= float(_hero_stats().bite) * 1.2 * (RIVAL_OPEN_K if open2 else 1.0)
		_train("strength", 2.0, ev)
		# tgt.v = dir * 200.0
		tgt.v = dir * (320.0 if open2 else 240.0)
		_stagger(tgt)
		ev.append(["bite", tgt.p])
		_hit(ev, tgt.p, jump_from, 1.0 if open2 else 0.8, "rival")
		if open2:
			ev.append(["crit", tgt.p])

func _hurt_hero(dmg: float, from: Vector2, ev: Array) -> void:
	var h: Dictionary = hero
	if h.down_t > 0.0 or h.inv > 0.0:
		return
	h.hp -= dmg
	h.inv = 0.45
	# h.v = (h.p - from).normalized() * 320.0
	h.v = (h.p - from).normalized() * (300.0 + 12.0 * minf(dmg, 20.0))   # a harder blow throws it further
	ev.append(["kick", from])
	_hit(ev, h.p, from, dmg / 16.0, "hero")
	if h.hp <= 0.0:
		h.hp = 0.0
		h.down_t = 3.0
		hold_id = -1
		hunger = maxf(0.0, hunger - 10.0)
		downs += 1
		ev.append(["down"])

func _hurt_wolf(w: Dictionary, dmg: float, ev: Array) -> void:
	if w.down_t > 0.0:
		return
	w.hp -= dmg
	if w.hp <= 0.0:
		w.hp = 0.0
		w.down_t = WOLF_DOWN_SECS
		w.biting = false
		downs += 1
		ev.append(["wolf_down", w.name])

func _kill(e: Dictionary, ev: Array) -> void:
	var spk: Dictionary = Data.SPECIES[e.sp]
	if bool(spk.get("small", false)):
		e.alive = false
		hold_id = -1
		hold_progress = 0.0
		kills_by[e.sp] = int(kills_by.get(e.sp, 0)) + 1
		xp += 8
		_train("strength", 5.0, ev)
		hunger = minf(100.0, hunger + float(spk.get("food", 12.0)))
		if target_id == e.id:
			target_id = -1
		ev.append(["kill", e.p])
		if bed != null:
			bed.on_kill(e.p)
		ev.append(["snack", e.p])
		if wild != null:
			wild.on_kill(e, ev)
		return
	e.alive = false
	last_kill_p = e.p
	hold_id = -1
	hold_progress = 0.0
	kills += 1
	kills_by[e.sp] = int(kills_by.get(e.sp, 0)) + 1
	xp += 80 if e.sp == "bison" else 40
	_hit(ev, e.p, hero.p, 1.0, "kill")
	if bool(e.get("prime", false)):
		# The herd's leader: the reward again on top, and the pack learns from it.
		primes += 1
		xp += 80 if e.sp == "bison" else 40
		hunger = minf(100.0, hunger + 17.0)
		if not pack.is_empty():
			_train("pack", 10.0, ev)
		ev.append(["prime", e.p])
	_train("strength", 14.0, ev)
	if not pack.is_empty():
		_train("pack", 8.0, ev)
	hunger = minf(100.0, hunger + 38.0)
	hero.hp = minf(hero.max_hp, hero.hp + 25.0)
	for w in pack:
		if w.down_t <= 0.0:
			w.hp = minf(w.max_hp, w.hp + 25.0)
	if target_id == e.id:
		target_id = -1
	ev.append(["kill", e.p])
	if bed != null:
		bed.on_kill(e.p)
	ev.append(["fed"])
	if wild != null:
		wild.on_kill(e, ev)
	if life != null:
		life.on_kill(e, ev)

# ---------- pack ----------

func _nearest_rival(from: Vector2, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := reach
	for r in rivals:
		if r.alive and r.mode != "flee" and r.mode != "yield" and not r.has("lone"):
			var d: float = r.p.distance_to(from)
			if d < bd:
				bd = d
				best = r
	return best

func _pack(delta: float, _ev: Array) -> void:
	var h: Dictionary = hero
	var tgt: Dictionary = animal(target_id) if target_id != -1 else {}
	if not tgt.is_empty() and not tgt.alive:
		tgt = {}
	var wise: float = 1.2 if has_ability("wisdom") else 1.0
	var slot := 0
	for w in pack:
		slot += 1
		if w.down_t > 0.0:
			w.down_t -= delta
			w.v = Vector2.ZERO
			if w.down_t <= 0.0:
				w.hp = w.max_hp * 0.5
			continue
		var r: Dictionary = ROLES[w.role]
		w.biting = false
		if bool(mission.get("duel", false)):
			# The pack watches the duel from a ring round the arena and does not take sides.
			var ring: Vector2 = landmark + Vector2.RIGHT.rotated(TAU * float(slot) / float(maxi(1, pack.size())) + 0.4) * 360.0
			var tw: Vector2 = ring - w.p
			w.v = (w.v as Vector2).lerp(tw.normalized() * minf(TROT * 1.2, tw.length() * 3.0), minf(1.0, delta * 5.0))
			w.p = _move(w.p, w.v, delta, true)
			continue
		var eff: float = (1.2 if command == r.natural else 1.0) * wise * (1.0 + 0.015 * _sk("pack"))
		var goal: Vector2 = _formation(h, slot)
		var sprinting_w := false
		var cmd := command
		# No marked target: pick the nearest, or fall back to following.
		if cmd in ["drive", "flank", "strike"] and tgt.is_empty():
			target_id = pick_target(h.p)
			tgt = animal(target_id) if target_id != -1 else {}
			if tgt.is_empty():
				cmd = "rally"
		match cmd:
			"hold":
				goal = w.p
			"scout":
				if w.role == "scout":
					goal = h.p + (h.face as Vector2) * 520.0
			"drive":
				if w.role == "chaser":
					var away: Vector2 = (tgt.p - h.p).normalized()
					goal = tgt.p - away * 90.0
					sprinting_w = true
			"flank":
				if w.role != "scout":
					var away2: Vector2 = (tgt.p - h.p).normalized()
					var side: Vector2 = away2.orthogonal() * (1.0 if w.role == "attacker" else -1.0)
					goal = tgt.p + away2 * 260.0 + side * 140.0   # cut the escape line
					sprinting_w = w.p.distance_to(goal) > 150.0
			"strike":
				if not tgt.is_empty():
					goal = tgt.p
					sprinting_w = w.p.distance_to(tgt.p) > 120.0
			"guard":
				# Stay tight round the leader; the guardian takes the front.
				var ang: float = TAU * float(slot) / float(maxi(1, pack.size())) + 0.6
				goal = h.p + Vector2.RIGHT.rotated(ang) * (110.0 if w.role == "guardian" else 150.0)
		# Sable, the alpha, runs ahead to the place she has just called (acts I-III).
		if w.role == "leader" and free and orders.is_empty():
			goal = landmark + Vector2(190.0, 70.0)
			sprinting_w = w.p.distance_to(goal) > 500.0
		if w.role == "leader" and not orders.is_empty() and order_i < orders.size():
			var mk = order_marker()
			if mk != null:
				goal = (mk as Vector2) + Vector2(80.0, -60.0)
				sprinting_w = w.p.distance_to(goal) > 320.0
		# Rival wolves in reach pull a wolf off whatever it was doing (not on Hold, not the scout).
		var reach := 80.0 if cmd == "hold" else (420.0 if (cmd == "guard" or w.role == "guardian") else 260.0)
		if w.role == "scout":
			reach = minf(reach, 160.0)
		var rv: Dictionary = _nearest_rival(w.p, reach)
		if bool(rv.get("alpha", false)):
			rv = {}
		var bit_rival := false
		if not rv.is_empty():
			goal = rv.p
			sprinting_w = w.p.distance_to(rv.p) > 140.0
			if w.p.distance_to(rv.p) < 72.0:
				bit_rival = true
				w.biting = true
				rv.hp -= float(r.bite) * 1.1 * delta * eff
		var to: Vector2 = goal - w.p
		var spd: float = TROT * r.speed * (SPRINT_MULT if sprinting_w and w.stam > 1.0 else 1.0) * eff
		if rally_t > 0.0:
			spd *= 1.2
		if sneaking and not sprinting_w and w.role != "leader":
			spd *= 0.55   # the pack creeps along behind a sneaking wolf
		if sprinting_w and w.stam > 1.0:
			w.stam = maxf(0.0, w.stam - SPRINT_COST * 0.55 * delta)
		else:
			w.stam = minf(w.max_stam, w.stam + STAM_REGEN * _regen_mult() * delta)
		spd *= ground_speed(w.p)
		spd *= slope_mult(w.p, to)
		var want: Vector2 = to.normalized() * minf(spd, to.length() * 4.0)
		for o in pack:
			if o != w and o.down_t <= 0.0:
				var dd: Vector2 = w.p - o.p
				if dd.length() < 40.0 and dd.length() > 0.01:
					want += dd.normalized() * 90.0
		var hd: Vector2 = w.p - h.p
		if hd.length() < 46.0 and hd.length() > 0.01:
			want += hd.normalized() * 90.0
		w.v = (w.v as Vector2).lerp(want, minf(1.0, delta * 5.0))
		w.p = _move(w.p, w.v, delta, true)
		if w.role == "leader":
			var tn := alpha_trail.size()
			if tn == 0 or alpha_trail[tn - 1].distance_to(w.p) >= ALPHA_STEP:
				alpha_trail.append(w.p)
				if tn > 520:
					alpha_trail = alpha_trail.slice(tn - 400)
		# Harry the target and bite it when close.
		if not bit_rival and not tgt.is_empty() and w.p.distance_to(tgt.p) < 150.0 and cmd in ["drive", "flank", "strike"]:
			if w.role == "chaser":
				tgt.stam = maxf(0.0, tgt.stam - 9.0 * delta * eff)
			elif cmd == "strike" and w.role != "scout" and w.p.distance_to(tgt.p) < 90.0:
				w.biting = true
				tgt.stam = maxf(0.0, tgt.stam - 14.0 * delta * (float(r.bite) / 12.0) * eff)

## The alpha among the packmates (acts I-III), or {}.
func alpha() -> Dictionary:
	for w in pack:
		if str(w.role) == "leader":
			return w
	return {}

## Her tracks from where the hero can pick them up to where she is now. Empty where she has not run.
func _alpha_tracks() -> PackedVector2Array:
	var n := alpha_trail.size()
	if n < 2:
		return PackedVector2Array()
	var bi := 0
	var bd := 1e18
	for i in n:
		var d: float = alpha_trail[i].distance_squared_to(hero.p)
		if d < bd:
			bd = d
			bi = i
	return alpha_trail.slice(mini(bi, n - 2))

func _formation(h: Dictionary, slot: int) -> Vector2:
	var back: Vector2 = -(h.face as Vector2)
	var side: Vector2 = back.orthogonal() * (float((slot % 3) - 1) * 62.0)
	return h.p + back * (60.0 + 38.0 * slot) + side

# ---------- herd ----------

func _herd(delta: float, ev: Array) -> void:
	var sums := {}
	var counts := {}
	for e in herd:
		if e.alive:
			sums[e.g] = (sums.get(e.g, Vector2.ZERO) as Vector2) + e.p
			counts[e.g] = int(counts.get(e.g, 0)) + 1
	if counts.is_empty():
		_trails(delta)
		return
	var wolves: Array = []
	var creep: Array = []          # per wolf: it is sneaking (the hero, and packmates not running)
	if hero.down_t <= 0.0:
		wolves.append(hero.p)
		creep.append(sneaking)
	for w in pack:
		if w.down_t <= 0.0:
			wolves.append(w.p)
			creep.append(sneaking and (w.v as Vector2).length() < 440.0)
	var alarm := false
	_herd_frame += 1
	_herd_defends(delta, ev)
	for e in herd:
		if not e.alive:
			continue
		var sp: Dictionary = Data.SPECIES[e.sp]
		if str(e.get("chg", "")) != "":
			_charge_step(e, sp, delta, ev)
			continue
		# Far from every wolf and calm (2026-12-16, the land doubled): no threat to work out, and it ambles on
		# every fourth step only (cheap on phones).
		var near_any := false
		for wp0 in wolves:
			if (e.p as Vector2).distance_squared_to(wp0) < 2600.0 * 2600.0:
				near_any = true
				break
		if not near_any and not bool(e.flee) and e.id != hold_id:
			if (_herd_frame + int(e.id)) % 4 != 0:
				continue
			e.stam = minf(e.max_stam, e.stam + ELK_REGEN * delta * 4.0)
			e.prog = maxf(0.0, float(e.prog) - 0.48 * delta)
			e.kick_t = maxf(0.0, e.kick_t - delta * 4.0)
			var act0: float = Data.activity(str(e.sp), clock) if free else 1.0
			e["rest"] = act0 < 0.4
			e.wander += rng.randf_range(-1.2, 1.2) * delta * 2.0
			var want0: Vector2 = Vector2.RIGHT.rotated(e.wander) * 28.0 * (0.12 if bool(e.rest) else 1.0)
			var back0: Vector2 = (e.home as Vector2) - e.p
			if back0.length() > 700.0:
				want0 += back0.normalized() * 40.0
			if (routes.has(int(e.g)) or (life != null and life.moving(int(e.g)))) and back0.length() > 260.0:
				want0 = back0.normalized() * (55.0 if back0.length() < 1500.0 else 120.0)   # a migrating herd walks on together
			want0 += _tide_push(e, sp)
			e.v = want0
			e.p = _move(e.p, e.v, delta * 4.0, false)
			continue
		e.kick_t = maxf(0.0, e.kick_t - delta) if e.id != hold_id else e.kick_t
		if e.id != hold_id:
			e.prog = maxf(0.0, float(e.prog) - 0.12 * delta)
		if e.id == hold_id:
			e.flee = false
			continue
		var centre: Vector2 = (sums[e.g] as Vector2) / float(counts[e.g])
		var threat := Vector2.ZERO
		# Sleep cycles (2026-12-16): a resting animal notices less and hardly moves.
		var act: float = Data.activity(str(e.sp), clock) if free else 1.0
		e["rest"] = act < 0.4 and not bool(e.flee)
		var awake_k: float = 0.65 if bool(e.rest) else 1.0
		for wi in wolves.size():
			var wp: Vector2 = wolves[wi]
			var d: float = e.p.distance_to(wp)
			# A trotting wolf is quiet, a sprinting one alarms from further away; a sneaking one gets very close.
			var quiet: float = 1.0 if hero.v.length() > 380.0 or d < 300.0 else 0.55
			if bool(creep[wi]) and not bool(e.flee):
				quiet = SNEAK_ALERT * (1.0 - 0.05 * _sk("sneak"))
				# Creeping inside the distance at which a walking wolf would have been noticed: that is the practice.
				if wi == 0 and d < float(sp.alert) * 0.55 and hero.v.length() > 20.0:
					_train("sneak", 1.5 * delta, ev)
			var reach: float = float(sp.alert) * quiet * (0.7 if weather == "blizzard" else 1.0) * (NIGHT_ALERT if is_night() else 1.0) * awake_k
			if wild != null and d < reach * 1.6:
				reach *= wild.alert_k(e.p, wp)
			if d < reach:
				threat += (e.p - wp).normalized() * (reach - d)
		var want := Vector2.ZERO
		if threat != Vector2.ZERO:
			if not e.flee:
				e.flee = true
				alarm = true
			var factor: float = 0.45 + 0.55 * (e.stam / e.max_stam)
			# var spd: float = float(sp.speed) * SPD_K * factor * ground_speed(e.p) * (0.82 if on_ice(e.p) else 1.0)
			var spd: float = float(sp.speed) * SPD_K * factor * prey_ground(sp, e.p) * (0.82 if on_ice(e.p) else 1.0)
			var dir: Vector2 = threat.normalized()
			# A seal makes for the sea (2026-12-29): once it is swimming it is faster than any wolf.
			if bool(sp.get("sea", false)) and terrain != null and float(terrain.coast_at(e.p)) > -0.3 and float(terrain.sea_depth(e.p)) < 0.7:
				dir = (dir * 0.6 + (terrain.seaward(e.p) as Vector2)).normalized()
			# Healthy herd animals bunch together; the weak one lags (design §5.2).
			var coh: Vector2 = centre - e.p
			if bool(sp.herd) and not e.weak and coh.length() > 220.0:
				dir = (dir + coh.normalized() * 0.4).normalized()
			var edge := Vector2.ZERO
			if e.p.x < 200.0: edge.x += 1.0
			if e.p.x > W - 200.0: edge.x -= 1.0
			if e.p.y < 200.0: edge.y += 1.0
			if e.p.y > H - 200.0: edge.y -= 1.0
			want = (dir + edge * 1.6).normalized() * spd
			want *= slope_mult(e.p, want)
			# e.stam = maxf(0.0, e.stam - ELK_DRAIN * delta)
			# 2026-12-29: a seal that is swimming is at home, it gets its wind back even while it flees (with its
			# wind it outswims a sprinting wolf: 1080 px/s against about 900; on the sand it tires in five seconds).
			if bool(sp.get("sea", false)) and terrain != null and not terrain.frozen and float(terrain.water_at(e.p)) > 0.45:
				e.stam = minf(e.max_stam, e.stam + ELK_REGEN * delta)
			else:
				e.stam = maxf(0.0, e.stam - ELK_DRAIN * delta)
		else:
			e.flee = false
			e.stam = minf(e.max_stam, e.stam + ELK_REGEN * delta)
			e.wander += rng.randf_range(-1.2, 1.2) * delta
			want = Vector2.RIGHT.rotated(e.wander) * 28.0 * (0.12 if bool(e.get("rest", false)) else 1.0)
			var back: Vector2 = (e.home as Vector2) - e.p
			if back.length() > 700.0:
				want += back.normalized() * 40.0
			if (routes.has(int(e.g)) or (life != null and life.moving(int(e.g)))) and back.length() > 260.0:
				want = back.normalized() * (55.0 if back.length() < 1500.0 else 120.0)
			want += _tide_push(e, sp)
		# Boar and musk oxen (2026-12-16) stand their ground while fresh: they turn on a wolf that comes close and charge.
		if bool(sp.get("fights", false)) and not e.weak and e.stam > e.max_stam * 0.45 and hero.down_t <= 0.0 and e.p.distance_to(hero.p) < 320.0:
			var to_h: Vector2 = (hero.p as Vector2) - e.p
			want = to_h.normalized() * float(sp.speed) * SPD_K * 0.75
			e.stam = maxf(0.0, e.stam - ELK_DRAIN * 0.6 * delta)
			if to_h.length() < 120.0 and e.kick_t <= 0.0:
				e.kick_t = 1.7
				_hurt_hero(float(sp.kick) * 0.8, e.p, ev)
		e.v = (e.v as Vector2).lerp(want, minf(1.0, delta * 4.0))
		e.p = _move(e.p, e.v, delta, false)
	_trails(delta)
	if alarm:
		ev.append(["alarm"])

## The herd stands by its leader (2026-12-22): while the hero holds the leader, a healthy herd-mate turns,
## paws the ground (the warning) and charges. Let go and move, jump clear, or have the pack on Guard.
func _herd_defends(delta: float, ev: Array) -> void:
	_def_t = maxf(0.0, _def_t - delta)
	if hold_id == -1 or _def_t > 0.0 or hero.down_t > 0.0:
		return
	var held: Dictionary = animal(hold_id)
	if held.is_empty() or not bool(held.get("prime", false)):
		return
	_def_t = 1.6
	var want_n: int = 2 if rank_i >= 4 else 1
	for e in herd:
		if str(e.get("chg", "")) != "":
			want_n -= 1
	while want_n > 0:
		want_n -= 1
		var best: Dictionary = {}
		var bd := 900.0
		for e in herd:
			if not e.alive or int(e.g) != int(held.g) or int(e.id) == hold_id or bool(e.weak) or str(e.get("chg", "")) != "":
				continue
			if float(e.get("chg_until", 0.0)) > time or float(e.stam) < float(e.max_stam) * 0.3:
				continue
			var d: float = (e.p as Vector2).distance_to(hero.p)
			if d < bd and d > 140.0:
				bd = d
				best = e
		if best.is_empty():
			return
		best["chg"] = "wind"
		best["chg_t"] = CHARGE_TELE
		best["tele"] = 0.0
		ev.append(["tele", best.p, -1])
		ev.append(["charge_warn", best.p])

func _charge_end(e: Dictionary) -> void:
	e["chg"] = ""
	# 2026-12-23: a breather for the whole herd after each charge (a simulated chase had 10-16 charges per leader
	# at rank 1: another herd-mate started 1.6 s after the last, so nearly every hold was broken). Shorter higher up.
	_def_t = maxf(_def_t, CHARGE_REST - 0.5 * float(mini(rank_i, 4)))
	e["tele"] = 0.0
	e["chg_until"] = time + 7.0
	e.flee = true

func _charge_step(e: Dictionary, sp: Dictionary, delta: float, ev: Array) -> void:
	e["chg_t"] = float(e.chg_t) - delta
	if str(e.chg) == "wind":
		e.v = Vector2.ZERO
		e["tele"] = clampf(1.0 - float(e.chg_t) / CHARGE_TELE, 0.0, 1.0)
		e["face_to"] = hero.p
		if float(e.chg_t) <= 0.0:
			e["chg"] = "run"
			e["chg_t"] = CHARGE_TIME
			e["chg_dir"] = ((hero.p as Vector2) - (e.p as Vector2)).normalized()   # set now: a wolf that moves is missed
			e["tele"] = 0.0
			ev.append(["charge", e.p])
		return
	e.v = (e.chg_dir as Vector2) * float(sp.speed) * SPD_K * 1.35
	e.p = _move(e.p, e.v, delta, false)
	e.stam = maxf(0.0, float(e.stam) - ELK_DRAIN * delta)
	if command == "guard":
		for w in pack:
			if w.down_t <= 0.0 and (w.p as Vector2).distance_to(e.p) < 95.0:
				_charge_end(e)
				ev.append(["blocked", e.p])
				_train("pack", 4.0, ev)
				return
	if hero.down_t <= 0.0 and (e.p as Vector2).distance_to(hero.p) < CHARGE_HIT:
		if jump_t > 0.0:
			dodges += 1
			_train("agility", 6.0, ev)
			ev.append(["dodge", hero.p])
		else:
			_hurt_hero(float(sp.kick) * 1.2, e.p, ev)
			hold_id = -1                 # the hold is broken (what was won of it stays on the animal)
			hold_progress = 0.0
		_charge_end(e)
		return
	if float(e.chg_t) <= 0.0:
		_charge_end(e)

func _trails(delta: float) -> void:
	if sense_t > 0.0 and int(time * 4.0) != int((time - delta) * 4.0):
		for e in herd:
			if e.alive:
				trails.append([e.id, e.p, 0.0])
	for t in trails:
		t[2] += delta
	trails = trails.filter(func(t): return t[2] < 6.0)
	if trails.size() > 400:
		trails = trails.slice(trails.size() - 400)

# ---------- rivals, raids ----------

func _spawn_rival(p: Vector2, boss: bool, mode: String, home: Vector2) -> void:
	rivals.append({"id": _next_rival, "p": _clamp(p), "v": Vector2.ZERO, "hp": BOSS_HP if boss else RIVAL_HP,
		"max_hp": BOSS_HP if boss else RIVAL_HP, "boss": boss, "mode": mode, "home": home, "alive": true,
		"bite_t": 0.0, "flee_t": 0.0, "wander": rng.randf() * TAU})
	_next_rival += 1

## Raid waves: [secs, count, boss] from the mission; they come in from the raid points and head for the den.
func _waves(ev: Array) -> void:
	var wl: Array = mission.get("waves", [])
	while waves_i < wl.size() and time >= float(wl[waves_i][0]):
		var wv: Array = wl[waves_i]
		waves_i += 1
		for k in int(wv[1]):
			var src: Vector2 = raid_points[(k + waves_i) % raid_points.size()]
			var at := src + Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90))
			_spawn_rival(at, bool(wv[2]) and k == 0, "raid", den)
		ev.append(["wave", int(wv[1])])

func _rivals(delta: float, ev: Array) -> void:
	_busy = 0
	for r0 in rivals:
		if r0.alive and str(r0.get("mode", "")) != "flee" and str(r0.get("st", "")) in ["windup", "lunge"]:
			_busy += 1
	for r in rivals:
		if not r.alive:
			continue
		if bool(r.get("alpha", false)):
			_alpha_ai(r, delta, ev)
			continue
		if r.has("lone") and life != null:
			life.lone_step(r, delta, ev)   # a lone wolf: wary, not an enemy
			continue
		r.bite_t = maxf(0.0, float(r.bite_t) - delta)
		r.v = (r.v as Vector2) * maxf(0.0, 1.0 - delta * 6.0)
		if r.mode == "flee":
			r.flee_t -= delta
			var away: Vector2 = r.p - _nearest_wolf_pos(r.p)
			r.p = _clamp(r.p + away.normalized() * 320.0 * delta)
			if r.flee_t <= 0.0:
				r.alive = false
			continue
		if r.hp <= float(r.max_hp) * 0.28:
			r.mode = "flee"
			r.flee_t = 3.5
			driven_off += 1
			ev.append(["rival_off", r.p])
			continue
		var boss: bool = r.boss
		var aggro: float = 700.0 if boss else (380.0 if r.mode == "raid" else 480.0)
		var target_p := Vector2.ZERO
		var target_w: Dictionary = {}
		var on_hero := false
		var bd := aggro
		if hero.down_t <= 0.0 and r.p.distance_to(hero.p) < bd:
			bd = r.p.distance_to(hero.p)
			target_p = hero.p
			on_hero = true
		for w in pack:
			if w.down_t <= 0.0 and r.p.distance_to(w.p) < bd:
				bd = r.p.distance_to(w.p)
				target_p = w.p
				target_w = w
				on_hero = false
		var want := Vector2.ZERO
		var spd: float = RIVAL_SPEED * (0.94 if boss else 1.0) * ground_speed(r.p)
		r["stun_t"] = maxf(0.0, float(r.get("stun_t", 0.0)) - delta)
		if bd < aggro or str(r.get("st", "close")) in ["windup", "lunge"]:
			# var to: Vector2 = target_p - r.p
			# want = to.normalized() * spd * minf(1.0, to.length() / 40.0)
			# if to.length() < 62.0 and r.bite_t <= 0.0:
			# 	r.bite_t = 1.1
			# 	var dmg: float = 14.0 if boss else 7.0
			# 	if on_hero:
			# 		_hurt_hero(dmg, r.p, ev)
			# 	else:
			# 		_hurt_wolf(target_w, dmg, ev)
			# 2026-12-22: they no longer just run at a wolf and bite on a timer (see _rival_fight).
			if bd >= aggro:
				target_p = _nearest_wolf_pos(r.p)
			want = _rival_fight(r, target_p, spd, delta, ev)
		elif r.mode == "raid":
			var tod: Vector2 = den - r.p
			if tod.length() > 130.0:
				want = tod.normalized() * spd
			else:
				den_hp = maxf(0.0, den_hp - (6.0 if boss else 3.0) * delta)
		else:
			r.wander += rng.randf_range(-1.0, 1.0) * delta
			want = Vector2.RIGHT.rotated(r.wander) * 30.0
			var back: Vector2 = (r.home as Vector2) - r.p
			if back.length() > 260.0:
				want += back.normalized() * 60.0
		want *= slope_mult(r.p, want)
		r.p = _move(r.p, want + (r.v as Vector2), delta, true)

## How long a rival shows that it is about to lunge: shorter as the hero rises in rank, longer for a boss
## (its lunge hits harder and carries further).
func _tele_time(boss: bool) -> float:
	return 0.7 if boss else clampf(0.6 - 0.04 * float(rank_i), 0.36, 0.6)

## A rival wolf with a wolf to fight. It takes its own place on a ring round its target (each a different
## side, so two or three come from the flanks), and only some may attack at once. An attack is shown first
## (r.tele 0..1: it crouches), then it lunges in a straight line set when the wind-up ends: move aside or
## jump and it misses, and a miss leaves it open for longer. Open ("recover") it takes half as much again.
func _rival_fight(r: Dictionary, tp: Vector2, spd: float, delta: float, ev: Array) -> Vector2:
	var boss: bool = r.boss
	var st: String = str(r.get("st", "close"))
	var to: Vector2 = tp - (r.p as Vector2)
	var d: float = to.length()
	r["st_t"] = float(r.get("st_t", 0.0)) - delta
	r["cool_t"] = maxf(0.0, float(r.get("cool_t", 0.0)) - delta)
	if float(r.stun_t) > 0.0 and st != "lunge":
		return Vector2.ZERO
	match st:
		"windup":
			r["tele"] = clampf(1.0 - float(r.st_t) / _tele_time(boss), 0.0, 1.0)
			r["face_to"] = tp
			if float(r.st_t) <= 0.0:
				r["st"] = "lunge"
				r["st_t"] = LUNGE_TIME * (1.3 if boss else 1.0)
				r["dash"] = to.normalized() if d > 1.0 else Vector2.RIGHT
				r["hit"] = false
				r["tele"] = 0.0
				ev.append(["lunge", r.p])
			return Vector2.ZERO
		"lunge":
			var whiff := false
			if not bool(r.hit):
				var dmg: float = 18.0 if boss else 10.0
				if hero.down_t <= 0.0 and (r.p as Vector2).distance_to(hero.p) < LUNGE_HIT:
					r["hit"] = true
					if jump_t > 0.0:
						whiff = true
						dodges += 1
						_train("agility", 6.0, ev)
						ev.append(["dodge", hero.p])
					else:
						_hurt_hero(dmg, r.p, ev)
				else:
					for w in pack:
						if w.down_t <= 0.0 and (r.p as Vector2).distance_to(w.p) < LUNGE_HIT:
							r["hit"] = true
							_hurt_wolf(w, dmg, ev)
							break
			if whiff:
				r["missed"] = true
			if float(r.st_t) <= 0.0:
				_busy = maxi(0, _busy - 1)
				var miss: bool = not bool(r.hit) or bool(r.get("missed", false))
				r["st"] = "recover"
				r["st_t"] = RIVAL_RECOVER + (RIVAL_WHIFF if miss else 0.0)
				r["missed"] = false
			return (r.dash as Vector2) * LUNGE_SPEED
		"recover":
			if float(r.st_t) <= 0.0:
				r["st"] = "close"
				r["cool_t"] = rng.randf_range(0.7, 1.5)
			return -to.normalized() * spd * 0.25 if d > 1.0 else Vector2.ZERO
	var ring: float = RIVAL_RING * (1.15 if boss else 1.0)
	var ang: float = float(int(r.id)) * 2.399 + time * 0.3 * (1.0 if int(r.id) % 2 == 0 else -1.0)
	var spot: Vector2 = tp + Vector2.RIGHT.rotated(ang) * ring
	var ts: Vector2 = spot - (r.p as Vector2)
	var out: Vector2 = ts.normalized() * spd * minf(1.0, ts.length() / 50.0)
	if d < ring * 0.6 and d > 1.0:
		out -= to.normalized() * spd * 0.5       # too close: it backs off to its distance
	var most: int = 1 + (1 if rank_i >= 3 else 0) + (1 if rivals.size() >= 5 else 0)
	if d < ring * 1.5 and float(r.cool_t) <= 0.0 and _busy < most:
		_busy += 1
		r["st"] = "windup"
		r["st_t"] = _tele_time(boss)
		r["tele"] = 0.0
		ev.append(["tele", r.p, int(r.id)])
	return out

func _nearest_wolf_pos(from: Vector2) -> Vector2:
	var best: Vector2 = hero.p
	var bd: float = from.distance_to(best)
	for w in pack:
		var d: float = from.distance_to(w.p)
		if d < bd:
			bd = d
			best = w.p
	return best

# ---------- the alpha's duel (Campaign act IV) ----------

const ALPHA_HP := 170.0

## The pack's alpha as a rival wolf: she circles, lunges, and gives way at 26% (a yield, not a kill).
func _make_alpha(r: Dictionary) -> void:
	r.alpha = true
	r.max_hp = ALPHA_HP
	r.hp = ALPHA_HP
	r.boss = false
	r.mode = "duel"
	r.lunge_t = 2.4
	r.dash_t = 0.0
	r.dash_dir = Vector2.RIGHT
	r.side = 1.0 if rng.randf() < 0.5 else -1.0

func _alpha_ai(r: Dictionary, delta: float, ev: Array) -> void:
	r.bite_t = maxf(0.0, float(r.bite_t) - delta)
	r.lunge_t = float(r.lunge_t) - delta
	r.dash_t = maxf(0.0, float(r.dash_t) - delta)
	r.v = (r.v as Vector2) * maxf(0.0, 1.0 - delta * 6.0)
	if r.mode == "yield":
		return
	if r.hp <= float(r.max_hp) * 0.26:
		r.mode = "yield"
		alpha_yield = true
		ev.append(["alpha_yield", r.p])
		return
	if hero.down_t > 0.0:
		# The hero is down: the alpha rests and gets her breath back.
		r.hp = minf(float(r.max_hp), float(r.hp) + 6.0 * delta)
		return
	var to: Vector2 = hero.p - r.p
	var d := to.length()
	if d > 760.0:
		return      # she waits at Howl Point until the challenger comes close
	var hurt: float = 1.0 - float(r.hp) / float(r.max_hp)      # more furious as she weakens
	var want := Vector2.ZERO
	if r.dash_t > 0.0:
		want = (r.dash_dir as Vector2) * (680.0 + 120.0 * hurt)
	elif r.lunge_t <= 0.0 and d < 560.0:
		r.dash_t = 0.38
		r.dash_dir = to.normalized()
		r.lunge_t = rng.randf_range(1.5, 2.5) * (1.0 - 0.3 * hurt)
		r.side = -float(r.side) if rng.randf() < 0.4 else float(r.side)
		ev.append(["lunge", r.p])
	else:
		# Circle the hero at about 190 px, drifting in and out.
		var tangent: Vector2 = to.normalized().orthogonal() * float(r.side)
		var radial: Vector2 = to.normalized() * clampf((d - 190.0) / 190.0, -1.0, 1.0)
		want = (tangent * 0.9 + radial).normalized() * 330.0
	if d < 66.0 and r.bite_t <= 0.0:
		r.bite_t = 0.95
		_hurt_hero(9.0 + 5.0 * (1.0 if r.dash_t > 0.0 else 0.0), r.p, ev)
	want *= slope_mult(r.p, want)
	r.p = _move(r.p, want + (r.v as Vector2), delta, true)

# ---------- orders, scent, spotting ----------

## Called when the player taps Howl: a Howl near the den after finding prey is the scout's report.
func howl_tap() -> void:
	howled_t = 1.4
	if _howl_xp_cd <= 0.0:
		_howl_xp_cd = 20.0
		_train("pack", 3.0, pending_events)

func current_order() -> Dictionary:
	if order_i < orders.size():
		return orders[order_i]
	return {}

## Where the current order wants the hero, or null (bite / spot have no marker: the nose finds them).
func order_marker():
	var o: Dictionary = current_order()
	if o.is_empty():
		return null
	match str(o.k):
		"go", "hold":
			return o.at
		"report", "den":
			return den
		"howlpoint":
			return landmark
		# 2026-12-28: the later tasks' stages.
		"howlat":
			return o.at
		"summit":
			return terrain.peak if terrain != null and terrain.peak.x >= 0.0 else null
		"sleep":
			return den
		"plant":
			return _nearest_of(places, _plant_ready)
		"spring":
			return _nearest_of(places, _is_spring)
		"places":
			return null   # anywhere new: the map's dark parts are the hint
		"spotsp":
			var sb = null
			var sd := 1e18
			for e in herd:
				if e.alive and str(e.sp) == str(o.get("sp", "")) and (e.p as Vector2).distance_squared_to(hero.p) < sd:
					sd = (e.p as Vector2).distance_squared_to(hero.p)
					sb = e.p
			return sb
		"markin":
			var rgm: Dictionary = region(str(o.get("region", "")))
			var mb = null
			var md := 1e18
			for po in posts:
				if not po.marked and (rgm.is_empty() or (rgm.rect as Rect2).has_point(po.p)) and (po.p as Vector2).distance_squared_to(hero.p) < md:
					md = (po.p as Vector2).distance_squared_to(hero.p)
					mb = po.p
			return mb
		"pass":
			var rgp: Dictionary = region(str(o.get("region", "")))
			return rgp.pass if not rgp.is_empty() else null
		"drink":
			return order_water if order_water != Vector2.ZERO else null
		"fish":
			var fb = null
			var fd := 1e9
			for fs in fish:
				if float(fs.t) <= 0.0 and (fs.p as Vector2).distance_to(hero.p) < fd:
					fd = (fs.p as Vector2).distance_to(hero.p)
					fb = fs.p
			return fb
		"feed":
			return last_kill_p if last_kill_p != Vector2.ZERO else null
		"berries":
			return _nearest_of(berries, _has_berries)
		"scavenge":
			return _nearest_of(carcasses, _has_meat)
		"find":
			return _nearest_of(finds, _not_got)
		"denthing":
			if wild == null:
				return null
			if wild.carrying != "":
				return den
			var tk: Dictionary = wild.asked()
			return tk.p if not tk.is_empty() else null
		"bear":
			if wild == null:
				return null
			var bp2 = null
			var bd2 := 1e18
			for b in wild.bears:
				if str(b.mode) in ["roam", "warn", "charge", "sleep"] and (b.p as Vector2).distance_squared_to(hero.p) < bd2:
					bd2 = (b.p as Vector2).distance_squared_to(hero.p)
					bp2 = b.p
			return bp2
		"mark":
			var bp = null
			var bd := 1e9
			for po in posts:
				if not po.marked and (po.p as Vector2).distance_to(hero.p) < bd:
					bd = (po.p as Vector2).distance_to(hero.p)
					bp = po.p
			return bp
		"rivals":
			var rp = null
			var rd := 1e9
			for rv in rivals:
				if rv.alive and str(rv.mode) != "flee" and (rv.p as Vector2).distance_to(hero.p) < rd:
					rd = (rv.p as Vector2).distance_to(hero.p)
					rp = rv.p
			return rp
		"flank", "cut":
			var t: Dictionary = animal(order_target) if order_target != -1 else {}
			if t.is_empty() or not t.alive:
				return null
			var dir: Vector2 = ((t.p as Vector2) - _pack_centre()).normalized()
			if str(o.k) == "flank":
				return (t.p as Vector2) + dir * 200.0 + dir.orthogonal() * float(o.get("side", 1)) * 270.0
			return (t.p as Vector2) + dir * 640.0
	return null

func _pack_centre() -> Vector2:
	var c: Vector2 = hero.p
	var n := 1
	for w in pack:
		if w.down_t <= 0.0:
			c += w.p as Vector2
			n += 1
	return c / float(n)

func _begin_order(ev: Array) -> void:
	order_t = 0.0
	order_kills0 = kills
	order_off0 = driven_off
	order_target = -1
	if order_i >= orders.size():
		return
	var o: Dictionary = orders[order_i]
	if o.has("sp"):
		order_kills0 = int(kills_by.get(o.sp, 0))
	order_spot0 = spotted.size()
	order_fish0 = fish_caught
	order_find0 = finds_got()
	order_berry0 = berries_eaten
	order_scav0 = scavenged
	order_thing0 = wild.things_home if wild != null else 0
	order_bear0 = wild.bears_off if wild != null else 0
	order_plant0 = plants_eaten
	order_spring0 = springs_drunk
	order_mark0 = marked_count()
	order_place0 = places_found()
	order_sleep0 = int(bed.slept) if bed != null else 0
	if str(o.k) == "drink" and terrain != null:
		# order_water = terrain.wet_spot(hero.p)
		order_water = terrain.fresh_spot(hero.p)   # 2026-12-28: never the sea
		thirst = minf(thirst, 70.0)
	if str(o.k) == "rivals":
		_order_rivals(int(o.get("n", 1)))
	if str(o.k) in ["flank", "cut", "bite"]:
		order_target = pick_target(hero.p, 4000.0)
	ev.append(["order", order_i])

## Rival wolves for a "rivals" order: enough of them, a good run away from the hero, if the land has too few.
func _order_rivals(need: int) -> void:
	var have := 0
	for rv in rivals:
		if rv.alive and str(rv.mode) != "flee" and not bool(rv.get("alpha", false)):
			have += 1
	var side: Vector2 = (Vector2(W, H) / 2.0 - (hero.p as Vector2)).normalized()
	if side == Vector2.ZERO:
		side = Vector2.RIGHT
	side = side.rotated(rng.randf_range(-0.7, 0.7))
	var home: Vector2 = _clamp((hero.p as Vector2) + side * 1500.0)
	if terrain != null:
		home = terrain.dry_spot(home)
	for k in maxi(0, need - have):
		_spawn_rival(home + Vector2(rng.randf_range(-130, 130), rng.randf_range(-130, 130)), false, "patrol", home)

func _orders(delta: float, ev: Array) -> void:
	if orders.is_empty() or order_i >= orders.size() or hero.down_t > 0.0:
		return
	var o: Dictionary = orders[order_i]
	var r: float = float(o.get("r", 170.0))
	var done := false
	match str(o.k):
		"go":
			done = hero.p.distance_to(o.at) < r
		"hold":
			if hero.p.distance_to(o.at) < r:
				order_t += delta
			else:
				order_t = maxf(0.0, order_t - delta * 0.5)
			done = order_t >= float(o.get("secs", 4.0))
		"bite":
			var got: int = (int(kills_by.get(o.sp, 0)) if o.has("sp") else kills) - order_kills0
			done = got >= int(o.get("n", 1))
		"feed":
			# The pack eats: stay by the kill. It is rest, too.
			if last_kill_p == Vector2.ZERO:
				done = true
			elif hero.p.distance_to(last_kill_p) < maxf(r, 230.0):
				order_t += delta
				hero.hp = minf(hero.max_hp, hero.hp + 7.0 * delta)
				hero.stam = minf(hero.max_stam, hero.stam + 12.0 * delta)
				hunger = minf(100.0, hunger + 2.0 * delta)
			done = done or order_t >= float(o.get("secs", 4.0))
		"mark":
			if o.has("more"):   # 2026-12-28: so many more than when the stage began (or every post there is)
				done = marked_count() - order_mark0 >= mini(int(o.more), posts.size() - order_mark0)
			else:
				done = marked_count() >= mini(int(o.get("n", 1)), posts.size())
		"markin":
			# So many posts marked inside one land (or all it has).
			var rgk: Dictionary = region(str(o.get("region", "")))
			var have_m := 0
			var all_m := 0
			for po in posts:
				if rgk.is_empty() or (rgk.rect as Rect2).has_point(po.p):
					all_m += 1
					if po.marked:
						have_m += 1
			done = have_m >= mini(int(o.get("n", 1)), all_m)
		"summit":
			done = terrain == null or terrain.peak.x < 0.0 or hero.p.distance_to(terrain.peak) < maxf(r, 420.0)
		"howlat":
			done = hero.p.distance_to(o.at) < r and howled_t > 0.0
		"plant":
			done = plants_eaten - order_plant0 >= int(o.get("n", 1)) or _count_kind("plant") == 0
		"spring":
			done = springs_drunk - order_spring0 >= int(o.get("n", 1)) or _count_kind("spring") == 0
		"places":
			done = places_found() - order_place0 >= mini(int(o.get("more", 1)), places.size() - order_place0)
		"sleep":
			done = bed == null or int(bed.slept) > order_sleep0
		"spotsp":
			# One herd of this kind seen (none of its kind left alive: nothing to find, carry on).
			var any_sp := false
			for e in herd:
				if str(e.sp) == str(o.get("sp", "")):
					if e.alive:
						any_sp = true
					if spotted.has(e.g):
						done = true
			done = done or not any_sp
		"rivals":
			done = driven_off - order_off0 >= int(o.get("n", 1))
			if not done and order_marker() == null:
				_order_rivals(int(o.get("n", 1)) - (driven_off - order_off0))
		"den":
			done = hero.p.distance_to(den) < maxf(r, 260.0)
		"howlpoint":
			done = hero.p.distance_to(landmark) < maxf(r, 300.0) and howled_t > 0.0
		"flank", "cut":
			var mk = order_marker()
			if mk == null or kills > order_kills0:
				done = true       # the animal got away or was taken: carry on
			else:
				done = hero.p.distance_to(mk) < r
				if not done and int(time * 2.0) != int((time - delta) * 2.0):
					# The prey moves: keep aiming at the best one.
					var cur: Dictionary = animal(order_target)
					if cur.is_empty() or not cur.alive:
						order_target = pick_target(hero.p, 4000.0)
		"spot":
			if o.has("more"):
				done = spotted.size() - order_spot0 >= int(o.more)
			else:
				done = spotted.size() >= int(o.get("n", 1))
		"drink":
			done = thirst >= 95.0
		"sense":
			done = sense_t > 0.0
		"fish":
			done = fish_caught - order_fish0 >= int(o.get("n", 1))
		"berries":
			done = berries_eaten - order_berry0 >= int(o.get("n", 1))
		"scavenge":
			# Eaten at an old kill for a moment (or come with a full belly: the meat was found).
			if eating:
				order_t += delta
			done = order_t >= float(o.get("secs", 2.5)) or (scavenged > order_scav0 and hunger >= 99.0)
		"find":
			done = finds_got() - order_find0 >= int(o.get("n", 1))
		"denthing":
			done = wild == null or wild.things_home - order_thing0 >= int(o.get("n", 1)) or wild.asked().is_empty()
		"bear":
			done = wild == null or wild.bears_off - order_bear0 >= int(o.get("n", 1))
		"pass":
			var rgq: Dictionary = region(str(o.get("region", "")))
			done = rgq.is_empty() or bool(rgq.open)
		"report":
			done = reported
	if done:
		order_count += 1
		_train("pack", 10.0, ev)
		ev.append(["order_done", order_i])
		order_i += 1
		if free and order_i >= orders.size():
			# Sable's task is done: back to roaming.
			ev.append(["task_done", task_id])
			task_id = ""
			orders = []
			order_i = 0
			return
		_begin_order(ev)

## How far a counted stage has got, for the screen (2026-12-28): [have, need]; [] for a stage with nothing to
## count or only one of it. The same sums as _orders above.
func order_progress() -> Array:
	var o: Dictionary = current_order()
	if o.is_empty():
		return []
	var need: int = int(o.get("n", 1))
	var have := 0
	match str(o.k):
		"bite":
			have = (int(kills_by.get(o.sp, 0)) if o.has("sp") else kills) - order_kills0
		"find":
			have = finds_got() - order_find0
		"berries":
			have = berries_eaten - order_berry0
		"fish":
			have = fish_caught - order_fish0
		"rivals":
			have = driven_off - order_off0
		"denthing":
			have = (wild.things_home - order_thing0) if wild != null else 0
		"bear":
			have = (wild.bears_off - order_bear0) if wild != null else 0
		"plant":
			have = plants_eaten - order_plant0
		"spring":
			have = springs_drunk - order_spring0
		"mark":
			if o.has("more"):
				need = mini(int(o.more), posts.size() - order_mark0)
				have = marked_count() - order_mark0
			else:
				need = mini(need, posts.size())
				have = marked_count()
		"markin":
			var rgk: Dictionary = region(str(o.get("region", "")))
			var all_m := 0
			for po in posts:
				if rgk.is_empty() or (rgk.rect as Rect2).has_point(po.p):
					all_m += 1
					if po.marked:
						have += 1
			need = mini(need, all_m)
		"places":
			need = mini(int(o.get("more", 1)), places.size() - order_place0)
			have = places_found() - order_place0
		"spot":
			if o.has("more"):
				need = int(o.more)
				have = spotted.size() - order_spot0
			else:
				have = spotted.size()
		_:
			return []
	if need <= 1:
		return []
	return [clampi(have, 0, need), need]

## A herd comes to count as "found" once the hero is within sight (a blizzard shrinks the sight).
func _spot_check(ev: Array) -> void:
	if hero.down_t > 0.0:
		return
	var sight := 620.0 if weather != "blizzard" else 380.0
	if sense_t > 0.0:
		sight *= 1.6
	for e in herd:
		if e.alive and not spotted.has(e.g) and e.p.distance_to(hero.p) < sight and not bool((Data.SPECIES[e.sp] as Dictionary).get("small", false)):
			spotted[e.g] = true
			ev.append(["spotted", e.g, e.p])
	if not reported and spotted.size() >= 1 and hero.p.distance_to(den) < 300.0 and howled_t > 0.0:
		reported = true
		_pack_hunt(ev)

## The scout's report: the pack runs the herd down and feeds (the nearest weak animal to the hero's find).
func _pack_hunt(ev: Array) -> void:
	var best: Dictionary = {}
	var bd := 1e9
	for e in herd:
		if e.alive and spotted.has(e.g):
			var sc: float = e.p.distance_to(den) * (0.5 if e.weak else 1.0)
			if sc < bd:
				bd = sc
				best = e
	if not best.is_empty():
		best.alive = false
		last_kill_p = best.p
		hunger = minf(100.0, hunger + 38.0)
		xp += 30
		ev.append(["pack_hunt", best.p])
	ev.append(["reported"])

## The trail: a route from the hero to what the nose follows. Lit by Sense for SCENT_SHOW seconds
## (or always, in the pup's missions). The goal is the order's marker, a raider, or the best prey.
func _scent(delta: float) -> void:
	scent_t = maxf(0.0, scent_t - delta)
	_scent_cd -= delta
	# The alpha's tracks need no Sense: while she has called you somewhere, her prints are there to follow.
	# (Until 2026-12-13 the alpha's tracks and the pup's trail were always there; now every trail needs a Sense.)
	if not (scent_t > 0.0 or sense_t > 0.0):
		if scent.pts.size() > 0:
			scent.pts = PackedVector2Array()
		return
	if _scent_cd > 0.0 or terrain == null:
		return
	_scent_cd = 0.5
	var g: Array = _scent_goal()
	if g.is_empty():
		scent.pts = PackedVector2Array()
		return
	scent.kind = g[1] if str(g[1]) != "path" else "goal"
	scent.to = g[0]
	# Following the alpha = her real tracks, up to where she is now (owner 2026-12-13: "the footprints should
	# lead to the alpha... if the alpha hasnt been there yet, there shouldnt be foot prints").
	scent.tracks = str(g[1]) == "goal" and not alpha().is_empty()
	if scent.tracks:
		scent.pts = _alpha_tracks()
		return
	scent.pts = terrain.path(hero.p, g[0])

## How strongly the trail shows, 0..1 (it fades out over the last three seconds after a Sense).
func scent_lit() -> float:
	if sense_t > 0.0:
		return 1.0
	return clampf(scent_t / 3.0, 0.0, 1.0)

## How far along the trail the nose reaches, in world px (further from the Scout rank on).
func scent_reach() -> float:
	if guide_scent:
		return 3200.0
	if str(scent.kind) == "goal":
		return 2800.0
	return 2400.0 if has_ability("far_sense") else 1500.0

func _scent_goal() -> Array:
	if bool(mission.get("duel", false)):
		return []
	if mission.has("waves"):
		var near: Dictionary = {}
		var nd := 1e9
		for r in rivals:
			if r.alive and r.mode == "raid" and r.p.distance_to(hero.p) < nd:
				nd = r.p.distance_to(hero.p)
				near = r
		if not near.is_empty():
			return [near.p, "rival"]
	var mk = order_marker()
	if mk != null:
		var o: Dictionary = current_order()
		var ok: String = str(o.k)
		return [mk, "den" if ok in ["report", "den"] else ("rival" if ok == "rivals" else ("goal" if ok in ["go", "hold"] else "path"))]
	if not orders.is_empty() and order_i >= orders.size():
		return []
	var id := pick_target(hero.p, 99999.0)
	if id != -1:
		var a: Dictionary = animal(id)
		return [a.p, "weak" if a.weak else "prey"]
	return []

# ---------- extras: finds, old kills, berries, caves ----------

## Each frame: pick up a find in reach, eat at an old kill while standing at it, rest in a cave.
func _extras(delta: float, ev: Array) -> void:
	if hero.down_t > 0.0:
		eating = false
		return
	for fd in finds:
		if not fd.got and (fd.p as Vector2).distance_to(hero.p) < FIND_REACH:
			fd.got = true
			xp += 15
			ev.append(["find", fd.id, fd.name, fd.kind, fd.p])
	# Scavenging: stand at an old kill (not running) and eat; it is rest too, a little.
	var now := false
	if (hero.v as Vector2).length() < 120.0 and hunger < 99.5:
		for cc in carcasses:
			if float(cc.meat) > 0.0 and (cc.p as Vector2).distance_to(hero.p) < CARCASS_REACH and not _eat_cache_first():
				var bite_n: float = minf(float(cc.meat), 9.0 * delta)
				cc.meat = float(cc.meat) - bite_n
				hunger = minf(100.0, hunger + bite_n)
				hero.hp = minf(float(hero.max_hp), float(hero.hp) + 2.0 * delta)
				now = true
				if not eating:
					scavenged += 1
					ev.append(["scavenge", cc.p])
				break
	eating = now
	# A cave (the snow country's shelter): health and energy come back quickly inside.
	var cave := ""
	for pl in places:
		if (str(pl.kind) == "cave" or str(pl.kind) == "oldden") and (pl.p as Vector2).distance_to(hero.p) < CAVE_R:
			cave = str(pl.name)
	if cave != "":
		hero.hp = minf(float(hero.max_hp), float(hero.hp) + 3.0 * delta)
		hero.stam = minf(float(hero.max_stam), float(hero.stam) + STAM_REGEN * delta)
		if in_cave == "":
			ev.append(["cave", cave])
	in_cave = cave

## A fresh Bite with no animal in reach, beside a bush that still has berries: a mouthful.
func _eat_berries(ev: Array) -> bool:
	# A rare plant (2026-12-16): one bite mends, once a day each.
	for pl in places:
		if str(pl.kind) == "plant" and not bool(pl.used) and (pl.p as Vector2).distance_to(hero.p) < PLANT_R:
			pl.used = true
			pl.found = true
			pl.seen = true
			plants_eaten += 1
			hero.hp = minf(float(hero.max_hp), float(hero.hp) + PLANT_HEAL)
			hunger = minf(100.0, hunger + 4.0)
			ev.append(["plant", str(pl.name)])
			return true
	for bb in berries:
		if int(bb.n) > 0 and (bb.p as Vector2).distance_to(hero.p) < BERRY_REACH:
			bb.n = int(bb.n) - 1
			berries_eaten += 1
			hunger = minf(100.0, hunger + 6.0)
			ev.append(["berries", bb.p, int(bb.n)])
			return true
	return false

## Dawn: the old kills have meat again, the bushes berries, and the open land's dead animals are back with
## their herd (another of their kind walks in), so the land never runs empty.
## Bite on a full belly at a kill with meat: bury some for later. True when it did.
func _bury(ev: Array) -> bool:
	if hunger < 99.0 or caches.size() >= CACHE_MAX:
		return false
	for cc in carcasses:
		if float(cc.meat) >= 10.0 and (cc.p as Vector2).distance_to(hero.p) < CARCASS_REACH:
			var m: float = minf(CACHE_MEAT, float(cc.meat))
			cc.meat = float(cc.meat) - m
			var spot: Vector2 = (hero.p as Vector2) + (hero.face as Vector2) * 90.0
			if terrain != null and terrain.water_at(spot) > 0.1:
				spot = hero.p
			caches.append({"p": spot, "meat": m, "age": 0})
			ev.append(["cache", spot])
			return true
	return false

## Hungry at one of the wolf's caches: it digs up and eats from the cache (called in the scavenging step, a cache
## before a kill). True when it ate from one this step.
func _eat_cache_first() -> bool:
	if hunger >= 85.0:
		return false
	for c in caches:
		if (c.p as Vector2).distance_to(hero.p) < CARCASS_REACH and float(c.meat) > 0.0:
			return true
	return false

func _caches_step(delta: float, ev: Array) -> void:
	if caches.is_empty() or (hero.v as Vector2).length() >= 120.0 or hunger >= 85.0:   # dug up when hungry, not straight after
		return
	for c in caches:
		if float(c.meat) > 0.0 and (c.p as Vector2).distance_to(hero.p) < CARCASS_REACH:
			var b: float = minf(float(c.meat), 9.0 * delta)
			c.meat = float(c.meat) - b
			hunger = minf(100.0, hunger + b)
			if float(c.meat) <= 0.0:
				ev.append(["cache_gone", c.p])
			elif not bool(c.get("dug", false)):
				c["dug"] = true
				ev.append(["cache_dig", c.p])
			break
	caches = caches.filter(func(c): return float(c.meat) > 0.0)

func _restock() -> void:
	# Caches go off after CACHE_DAYS dawns.
	for c in caches:
		c.age = int(c.age) + 1
	caches = caches.filter(func(c): return int(c.age) < CACHE_DAYS)
	for pl in places:
		pl.used = false   # rare plants grow again
	for cc in carcasses:
		if not bool(cc.get("dyn", false)):   # the come-and-go kills are the life layer's
			cc.meat = MEAT
	for bb in berries:
		bb.n = BERRY_N
	if not free or life != null:
		return   # with the life layer (2026-12-22) herds breed and rival packs come and go by its rules: life.dawn
	# Rival packs fill up again overnight (2026-12-16): a land once cleared does not stay empty.
	for rg in mapd.get("rivals", []):
		var have := 0
		for r in rivals:
			if r.alive and (r.home as Vector2).distance_to(rg.at) < 10.0:
				have += 1
		if (rg.at as Vector2).distance_to(hero.p) < 2500.0:
			continue
		for k in maxi(0, int(rg.n) - have):
			_spawn_rival(terrain.dry_spot(rg.at), bool(rg.get("boss", false)) and k == 0 and have == 0, "patrol", rg.at)
	for e in herd:
		if e.alive:
			continue
		var sp: Dictionary = Data.SPECIES[e.sp]
		var p: Vector2 = (e.home as Vector2) + Vector2(rng.randf_range(-260, 260), rng.randf_range(-200, 200))
		if p.distance_to(hero.p) < 900.0:
			continue   # not out of thin air in front of the wolf: tomorrow
		e.alive = true
		e.flee = false
		e.p = terrain.dry_spot(_clamp(p)) if terrain != null else p
		e.v = Vector2.ZERO
		e.hp = float(sp.hp_weak) if e.weak else float(sp.hp)
		e.stam = e.max_stam
		e.prog = 0.0

func finds_got() -> int:
	var n := 0
	for fd in finds:
		if fd.got:
			n += 1
	return n

## The nearest of a list of {p, ...} that passes ok, or null.
func _nearest_of(list: Array, ok: Callable):
	var best = null
	var bd := 1e18
	for it in list:
		if ok.call(it) and (it.p as Vector2).distance_squared_to(hero.p) < bd:
			bd = (it.p as Vector2).distance_squared_to(hero.p)
			best = it.p
	return best

static func _has_meat(c: Dictionary) -> bool:
	return float(c.meat) > 0.0

static func _has_berries(b: Dictionary) -> bool:
	return int(b.n) > 0

static func _not_got(f: Dictionary) -> bool:
	return not bool(f.got)

static func _plant_ready(pl: Dictionary) -> bool:
	return str(pl.kind) == "plant" and not bool(pl.used)

static func _is_spring(pl: Dictionary) -> bool:
	return str(pl.kind) == "spring"

func _count_kind(kind: String) -> int:
	var n := 0
	for pl in places:
		if str(pl.kind) == kind:
			n += 1
	return n

# ---------- posts, objectives ----------

func _posts(ev: Array) -> void:
	for pl in places:
		# Big places are found from further off (2026-12-16: the land doubled; a landmark is seen, not stepped on).
		var reach: float = PLACE_REACH * float(REACH_K.get(str(pl.get("tier", "minor")), 1.0)) + float(pl.r)
		if not pl.found and (pl.p as Vector2).distance_to(hero.p) < reach:
			pl.found = true
			pl.seen = true
			ev.append(["found", pl.id, pl.name, pl.kind])
			_on_found(pl, ev)
	if hero.down_t > 0.0:
		return
	for p in posts:
		if not p.marked and (p.p as Vector2).distance_to(hero.p) < 80.0:
			p.marked = true
			xp += 10
			ev.append(["post", p.p])
	for rg in regions:
		if not rg.open and (rg.pass as Vector2).distance_to(hero.p) < 130.0:
			rg.open = true
			xp += 30
			ev.append(["pass", rg.id, rg.name])
			# A new land opens: its landmarks show on the map (the first thing a wolf sees over the pass).
			var shown := 0
			for pl in places:
				if str(pl.kind) == "landmark" and not pl.seen and (rg.rect as Rect2).has_point(pl.p):
					pl.seen = true
					shown += 1
			if shown > 0:
				ev.append(["revealed", shown, str(rg.name)])
	if not reached and landmark.distance_to(hero.p) < 170.0:
		var ok := pack.is_empty()
		for w in pack:
			if w.down_t <= 0.0 and w.p.distance_to(landmark) < 480.0:
				ok = true
		if ok:
			reached = true
			ev.append(["reached"])

## What finding a place does: a view shows the places round it, an encounter shows its secret, both give XP.
func _on_found(pl: Dictionary, ev: Array) -> void:
	match str(pl.kind):
		"landmark", "lookout", "peak":
			xp += 25 if str(pl.kind) == "peak" else 10
			var n := reveal_round(pl.p, float(pl.view))
			if n > 0:
				ev.append(["view", str(pl.name), n])
		"encounter":
			encounters_met += 1
			xp += 40
			var sec: Dictionary = {}
			for q in places:
				if str(q.kind) == "secret" and int(q.n) == int(pl.n):
					sec = q
			var txt: String = str(Places.ENCOUNTERS[int(pl.n)][1]) if int(pl.n) >= 0 and int(pl.n) < Places.ENCOUNTERS.size() else ""
			var shown_sec := ""
			if not sec.is_empty() and not bool(sec.seen):
				sec.seen = true
				shown_sec = str(sec.name)
			ev.append(["encounter", str(pl.name), txt, shown_sec])
		"secret":
			secrets_found += 1
			xp += 60
			var txt2: String = str(Places.SECRETS[int(pl.n)][1]) if int(pl.n) >= 0 and int(pl.n) < Places.SECRETS.size() else ""
			ev.append(["secret", str(pl.name), txt2])

## Every place within r of p that is not hidden goes on the map. Returns how many were new.
func reveal_round(p: Vector2, r: float) -> int:
	var n := 0
	if r <= 0.0:
		return 0
	for q in places:
		if not bool(q.seen) and not bool(q.hidden) and (q.p as Vector2).distance_to(p) < r:
			q.seen = true
			n += 1
	return n

## Places on the map (found or shown), and those really walked to.
func places_seen() -> int:
	var n := 0
	for pl in places:
		if pl.seen:
			n += 1
	return n

func marked_count() -> int:
	var n := 0
	for p in posts:
		if p.marked:
			n += 1
	return n

## Share of the map seen, in whole percent.
func scout_pct() -> int:
	var n := 0
	for b in revealed:
		if b == 1:
			n += 1
	return int(100.0 * float(n) / float(maxi(1, revealed.size())))

## The mission's goals with progress: [{t, sp, have, need, done}].
func objectives() -> Array:
	var out: Array = []
	for o in mission.get("objectives", []):
		var have := 0
		var need := 1
		match o.t:
			"hunt":
				need = int(o.n)
				have = int(kills_by.get(o.sp, 0)) if o.has("sp") else kills
			"scout":
				need = int(o.pct)
				have = scout_pct()
			"mark":
				need = int(o.n)
				have = marked_count()
			"reach":
				have = 1 if reached else 0
			"rivals":
				need = int(o.n)
				have = driven_off
			"defend":
				need = int(o.secs)
				have = int(time)
			"orders":
				need = maxi(1, orders.size())
				have = order_count
			"spot":
				need = int(o.n)
				have = spotted.size()
			"report":
				have = 1 if reported else 0
			"duel":
				have = 1 if alpha_yield else 0
		out.append({"t": o.t, "sp": str(o.get("sp", "")), "have": mini(have, need), "need": need, "done": have >= need})
	return out

func _check(ev: Array) -> void:
	if free:
		return
	if den_hp <= 0.0:
		_finish("fail", "den", ev)
		return
	var lim: float = float(mission.get("limit", 0))
	if lim > 0.0 and time > lim:
		_finish("fail", "time", ev)
		return
	var all_done := true
	for o in objectives():
		if not o.done:
			all_done = false
	if all_done:
		_finish("win", "", ev)

func _finish(what: String, why: String, ev: Array) -> void:
	over = true
	outcome = what
	fail_reason = why
	ev.append([what, why] if what == "fail" else [what])

## Stars for a win: 1 finish, +1 within the mission's par time, +1 if no wolf went down.
func result() -> Dictionary:
	var stars := 0
	if outcome == "win":
		stars = 1
		if time <= float(mission.get("par", 99999.0)):
			stars += 1
		if downs == 0:
			stars += 1
	return {"outcome": outcome, "stars": stars, "time": time, "downs": downs, "kills": kills, "xp": xp,
		"driven_off": driven_off}

func _reveal() -> void:
	var fr: int = int((ROLE_MODS[role] as Dictionary).get("fog", 7))
	if weather == "blizzard":
		fr = maxi(4, int(fr * 0.6))
	var pts: Array = [[hero.p, fr]]
	for w in pack:
		pts.append([w.p, 16 if w.role == "scout" else 5])
	for q in pts:
		var cx := int((q[0] as Vector2).x / TCELL)
		var cy := int((q[0] as Vector2).y / TCELL)
		var r: int = q[1]
		for y in range(maxi(0, cy - r), mini(FOG_H, cy + r + 1)):
			for x in range(maxi(0, cx - r), mini(FOG_W, cx + r + 1)):
				if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
					var fi: int = y * FOG_W + x
					if revealed[fi] == 0:
						revealed[fi] = 1
						revealed_new.append(fi)
	if revealed_new.size() > 100000:   # nobody is looking (a test, a headless run): repaint all when someone does
		revealed_new.clear()
		revealed_gen += 1

func _clamp(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 30.0, W - 30.0), clampf(p.y, 30.0, H - 30.0))

## Chunk of a world position (32 x 32 tiles of 32 px).
static func chunk_of(p: Vector2) -> Vector2i:
	return Vector2i(int(p.x / CHUNK), int(p.y / CHUNK))

## Chunks to keep loaded: a 3 x 3 square round the camera chunk, inside the map.
func chunks_around(c: Vector2i) -> Array:
	var out: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := Vector2i(c.x + dx, c.y + dy)
			if q.x >= 0 and q.y >= 0 and float(q.x) * CHUNK < W and float(q.y) * CHUNK < H:
				out.append(q)
	return out

## ❤ help: a full belly.
func feed() -> bool:
	if over or hunger >= 99.0:
		return false
	hunger = 100.0
	return true

# ---------- save ----------
## The map and mission are rebuilt by start() from the game's own setup record; this is
## only what moves.

func to_dict() -> Dictionary:
	var hs: Array = []
	for e in herd:
		hs.append([e.id, e.p.x, e.p.y, e.stam, e.weak, e.alive, e.hp])
	var ps: Array = []
	for w in pack:
		ps.append([w.p.x, w.p.y, w.hp, w.stam, w.down_t, str(w.role), str(w.name), int(w.get("wid", -1)), bool(w.get("story", true))])
	var rs: Array = []
	for r in rivals:
		if r.alive and not r.has("lone"):   # lone wolves are saved by the life layer
			rs.append([r.p.x, r.p.y, r.hp, r.max_hp, r.boss, r.mode, r.home.x, r.home.y, r.flee_t, bool(r.get("alpha", false))])
	var pm: Array = []
	for p in posts:
		pm.append(p.marked)
	return {"seed": seed_used, "time": time, "hero": [hero.p.x, hero.p.y, hero.hp, hero.stam], "pack": ps, "herd": hs,
		"rivals": rs, "posts": pm, "den_hp": den_hp, "downs": downs, "driven_off": driven_off, "kills_by": kills_by,
		"reached": reached, "waves_i": waves_i, "rally_cd": rally_cd, "pounce_cd": pounce_cd,
		"hunger": hunger, "kills": kills, "xp": xp, "command": command, "heir": heir_used,
		"order_i": order_i, "order_count": order_count, "order_t": order_t, "order_target": order_target, "order_off0": order_off0, "order_kills0": order_kills0, "order_spot0": order_spot0, "order_fish0": order_fish0,
		"thirst": thirst, "clock": clock, "day": day_n, "skills": skill_xp, "k": map_k, "task": task_id, "fish_caught": fish_caught, "open": _open_ids(), "found": _found_ids(), "rank": rank_i, "spotted": spotted.keys(),
		"reported": reported, "alpha_yield": alpha_yield, "fog": Marshalls.raw_to_base64(revealed),
		"north": float(mapd.get("north", 0.0)), "finds": _got_ids(), "meat": carcasses.map(func(c): return float(c.meat)),
		"berries": berries.map(func(b): return int(b.n)), "berries_eaten": berries_eaten, "scavenged": scavenged,
		"order_find0": order_find0, "order_berry0": order_berry0, "order_scav0": order_scav0,
		"east": float(mapd.get("east", 0.0)), "south": float(mapd.get("south", 0.0)), "shore": float(mapd.get("shore", 0.0)), "far": float(mapd.get("far", 0.0)), "fog_w": FOG_W, "fog_h": FOG_H,
		"routes": _routes_save(), "bed": bed.to_dict() if bed != null else {},
		"caches": caches.map(func(c): return {"x": (c.p as Vector2).x, "y": (c.p as Vector2).y, "m": float(c.meat), "a": int(c.age)}),
		"wild": wild.to_dict() if wild != null else {}, "order_thing0": order_thing0, "order_bear0": order_bear0,
		"order_plant0": order_plant0, "order_spring0": order_spring0, "order_mark0": order_mark0, "order_place0": order_place0, "order_sleep0": order_sleep0,
		"seen": _seen_ids(), "used": _used_ids(), "marker": [marker.x / map_k, marker.y / map_k] if marker.x >= 0.0 else [],
		"plants_eaten": plants_eaten, "springs_drunk": springs_drunk, "encounters": encounters_met, "secrets": secrets_found,
		"v": 2, "life": life.to_dict() if life != null else {}}

func _seen_ids() -> Array:
	var out: Array = []
	for pl in places:
		if pl.seen and not pl.found:
			out.append(pl.id)
	return out

func _used_ids() -> Array:
	var out: Array = []
	for pl in places:
		if pl.used:
			out.append(pl.id)
	return out

func _got_ids() -> Array:
	var out: Array = []
	for fd in finds:
		if fd.got:
			out.append(fd.id)
	return out

func _open_ids() -> Array:
	var out: Array = []
	for rg in regions:
		if rg.open:
			out.append(rg.id)
	return out

## Call after start() with the same map / mission / rank / role / roster.
func from_dict(d: Dictionary) -> void:
	thirst = float(d.get("thirst", thirst))
	clock = float(d.get("clock", clock))
	day_n = int(d.get("day", 1))
	skill_xp = {}
	var sx = d.get("skills", {})
	if sx is Dictionary:
		for sid in SKILLS:
			if sx.has(sid):
				skill_xp[sid] = float(sx[sid])
	# A world saved before the land grew: every saved spot moves out with it.
	var kf: float = map_k / float(d.get("k", WORLD_K))
	# A world saved before the North was added (2026-12-16): the old land now lies further down the map.
	var off := Vector2(0.0, float(mapd.get("north", 0.0)) - float(d.get("north", 0.0)) * kf)
	var moved: bool = kf != 1.0 or off != Vector2.ZERO
	# Migrating herds: where each had got to (saved in the land's own units, like the marker).
	var rsv: Dictionary = d.get("routes", {}) if d.get("routes", {}) is Dictionary else {}
	for key in rsv:
		var g: int = int(key)
		var arr: Array = rsv[key]
		if routes.has(g) and arr.size() >= 4:
			var r: Dictionary = routes[g]
			r.i = clampi(int(arr[0]), 0, (r.pts as Array).size() - 1)
			r.dir = 1 if int(arr[1]) >= 0 else -1
			r.home = terrain.dry_spot(Vector2(float(arr[2]), float(arr[3])) * map_k)
			for e in herd:
				if int(e.g) == g:
					e.home = r.home
	var got: Array = d.get("finds", [])
	for fd in finds:
		fd.got = got.has(fd.id)
	var meat: Array = d.get("meat", [])
	for i in mini(meat.size(), carcasses.size()):
		carcasses[i].meat = float(meat[i])
	var bn: Array = d.get("berries", [])
	for i in mini(bn.size(), berries.size()):
		berries[i].n = int(bn[i])
	berries_eaten = int(d.get("berries_eaten", 0))
	scavenged = int(d.get("scavenged", 0))
	order_find0 = int(d.get("order_find0", 0))
	order_berry0 = int(d.get("order_berry0", 0))
	order_scav0 = int(d.get("order_scav0", 0))
	if wild != null and d.get("wild", {}) is Dictionary:
		wild.from_dict(d.get("wild", {}))
	order_thing0 = int(d.get("order_thing0", 0))
	order_bear0 = int(d.get("order_bear0", 0))
	fish_caught = int(d.get("fish_caught", 0))
	var fnd: Array = d.get("found", [])
	var sn: Array = d.get("seen", [])
	var us: Array = d.get("used", [])
	for pl in places:
		if fnd.has(pl.id):
			pl.found = true
			pl.seen = true
		elif sn.has(pl.id):
			pl.seen = true
		pl.used = us.has(pl.id)
	caches.clear()
	for c in d.get("caches", []):
		if c is Dictionary:
			caches.append({"p": Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0))), "meat": float(c.get("m", 0.0)), "age": int(c.get("a", 0))})
	if bed != null and d.get("bed", {}) is Dictionary:
		bed.from_dict(d.get("bed", {}))
	var mk: Array = d.get("marker", [])
	marker = Vector2(float(mk[0]), float(mk[1])) * map_k if mk.size() == 2 else Vector2(-1, -1)
	plants_eaten = int(d.get("plants_eaten", 0))
	springs_drunk = int(d.get("springs_drunk", 0))
	encounters_met = int(d.get("encounters", 0))
	secrets_found = int(d.get("secrets", 0))
	for oid in d.get("open", []):
		open_region(str(oid))
	if free and str(d.get("task", "")) != "":
		set_task(Data.world_task(str(d.task)))
		pending_events.clear()
	time = float(d.get("time", 0.0))
	var hd: Array = d.get("hero", [])
	if hd.size() == 4:
		hero.p = Vector2(float(hd[0]), float(hd[1])) * kf + off
		if moved and terrain != null:
			hero.p = terrain.dry_spot(_clamp(hero.p))
		hero.hp = float(hd[2])
		hero.stam = float(hd[3])
	var pd: Array = d.get("pack", [])
	if free and not pd.is_empty() and (pd[0] as Array).size() > 8:
		# Saved with names (2026-12-22): the pack is the wolves that were in it, whoever they are (a save by place in
		# the list lost Sable after a reload at Challenger, and with her the last two tasks).
		pack.clear()
		for pw in pd:
			var ro: String = str(pw[5]) if ROLES.has(str(pw[5])) else "chaser"
			pack.append({"role": ro, "name": str(pw[6]), "p": Vector2(float(pw[0]), float(pw[1])) * kf + off, "v": Vector2.ZERO,
				"hp": float(pw[2]), "max_hp": 100.0, "stam": float(pw[3]), "max_stam": float(ROLES[ro].stamina), "biting": false,
				"down_t": float(pw[4]), "story": bool(pw[8])})
			if int(pw[7]) >= 0:
				pack.back()["wid"] = int(pw[7])
	else:
		for i in mini(pd.size(), pack.size()):
			pack[i].p = Vector2(float(pd[i][0]), float(pd[i][1])) * kf + off
			pack[i].hp = float(pd[i][2])
			pack[i].stam = float(pd[i][3])
			if pd[i].size() > 4:
				pack[i].down_t = float(pd[i][4])
	for hs in d.get("herd", []):
		var e: Dictionary = animal(int(hs[0]))
		if not e.is_empty():
			e.p = Vector2(float(hs[1]), float(hs[2])) * kf + off
			e.stam = float(hs[3])
			e.alive = bool(hs[5])
			if hs.size() > 6:
				e.hp = float(hs[6])
	if d.has("rivals"):
		rivals.clear()
		_next_rival = 0
		for rs in d.rivals:
			_spawn_rival(Vector2(float(rs[0]), float(rs[1])) * kf + off, bool(rs[4]), str(rs[5]), Vector2(float(rs[6]), float(rs[7])) * kf + off)
			var r: Dictionary = rivals.back()
			r.hp = float(rs[2])
			r.max_hp = float(rs[3])
			r.flee_t = float(rs[8])
			if rs.size() > 9 and bool(rs[9]):
				_make_alpha(r)
				r.hp = float(rs[2])
				r.mode = str(rs[5])
	var pm: Array = d.get("posts", [])
	for i in mini(pm.size(), posts.size()):
		posts[i].marked = bool(pm[i])
	den_hp = float(d.get("den_hp", 100.0))
	downs = int(d.get("downs", 0))
	driven_off = int(d.get("driven_off", 0))
	kills_by = d.get("kills_by", {})
	reached = bool(d.get("reached", false))
	waves_i = int(d.get("waves_i", 0))
	rally_cd = float(d.get("rally_cd", 0.0))
	pounce_cd = float(d.get("pounce_cd", 0.0))
	hunger = float(d.get("hunger", 70.0))
	kills = int(d.get("kills", 0))
	xp = int(d.get("xp", 0))
	command = str(d.get("command", "rally"))
	heir_used = bool(d.get("heir", false))
	order_i = clampi(int(d.get("order_i", 0)), 0, orders.size())
	order_count = int(d.get("order_count", 0))
	order_t = float(d.get("order_t", 0.0))
	order_spot0 = int(d.get("order_spot0", 0))
	order_fish0 = int(d.get("order_fish0", 0))
	order_off0 = int(d.get("order_off0", driven_off))
	order_target = int(d.get("order_target", -1))
	order_kills0 = int(d.get("order_kills0", kills))
	# 2026-12-28: set_task above began the stage afresh, which set every "when the stage began" count to now.
	# The saved ones go back here (the five older ones were read before set_task and lost: a reload in the middle
	# of "find three things" asked for all three again).
	order_find0 = int(d.get("order_find0", order_find0))
	order_berry0 = int(d.get("order_berry0", order_berry0))
	order_scav0 = int(d.get("order_scav0", order_scav0))
	order_thing0 = int(d.get("order_thing0", order_thing0))
	order_bear0 = int(d.get("order_bear0", order_bear0))
	order_plant0 = int(d.get("order_plant0", order_plant0))
	order_spring0 = int(d.get("order_spring0", order_spring0))
	order_mark0 = int(d.get("order_mark0", order_mark0))
	order_place0 = int(d.get("order_place0", order_place0))
	order_sleep0 = int(d.get("order_sleep0", order_sleep0))
	spotted = {}
	for g in d.get("spotted", []):
		spotted[int(g)] = true
	reported = bool(d.get("reported", false))
	alpha_yield = bool(d.get("alpha_yield", false))
	var fog = d.get("fog", "")
	revealed_gen += 1   # the map picture repaints the whole fog
	revealed_new.clear()
	if fog is String and fog != "":
		var raw := Marshalls.base64_to_raw(fog)
		if raw.size() == FOG_W * FOG_H and kf == 1.0:
			revealed = raw
		elif kf != 1.0 and int(d.get("fog_w", 0)) > 0 and raw.size() == int(d.get("fog_w", 0)) * int(d.get("fog_h", 0)):
			# A save from a smaller land (2026-12-16: the land doubled): each seen old cell paints the block of new
			# cells it grew into, so the seen country stays where it was.
			var ow2: int = int(d.fog_w)
			var oh2: int = int(d.fog_h)
			var dy2: float = off.y / TCELL
			var blk: int = int(ceil(kf))
			for oy in oh2:
				for ox in ow2:
					if raw[oy * ow2 + ox] == 0:
						continue
					var nx0: int = int(floor(ox * kf))
					var ny0: int = int(floor(oy * kf + dy2))
					for by in blk:
						var ny: int = ny0 + by
						if ny < 0 or ny >= FOG_H:
							continue
						for bx in blk:
							var nx: int = nx0 + bx
							if nx < FOG_W:
								revealed[ny * FOG_W + nx] = 1
		else:
			# A smaller land's fog (2026-12-16: the steppe and Millbrook grew the map right and down): copy it into
			# the top-left corner (row offset for a save from before the North).
			var ow: int = int(d.get("fog_w", 0))
			var oh: int = int(d.get("fog_h", 0))
			if ow <= 0:
				var old_w: float = W - float(mapd.get("east", 0.0))
				ow = int(old_w / TCELL)
				oh = raw.size() / maxi(1, ow)
			var dy: int = int(round(off.y / TCELL))
			if ow * oh == raw.size() and ow <= FOG_W:
				for y in oh:
					var ny: int = y + dy
					if ny < 0 or ny >= FOG_H:
						continue
					for x in ow:
						revealed[ny * FOG_W + x] = raw[y * ow + x]
	if life != null:
		life.from_dict(d.get("life", {}) if d.get("life", {}) is Dictionary else {})

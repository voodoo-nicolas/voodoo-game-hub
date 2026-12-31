extends RefCounted

## City Defense RELOADED (owner 2026-12-03): four missions, farm fields to a
## neon megacity. Planes cross the sky and drop bombs / fire missiles at the
## town; you tap the sky and your cannons burst shells there. A plane is worth
## coins (basic ones 10), a bomb or missile shot down 1. Coins buy more
## cannons on the empty build pads, upgrades, and from mission 2-4 a fire crew,
## flak guns, flares and SAM launchers. Anything that reaches the ground
## damages the city and starts a fire; a fire drains 1 coin a tick ("-1") and
## shrinks until it is out. After the waves a boss ship comes in: destroy it
## to clear the mission. City damage at 0 = mission lost.
## Pure simulation in world units (no Nodes), stepped by the game screen.
##
## Harder (owner 2026-12-30: "far too easy ... needs more enemies, more levels, more
## difficulty"; "cool that you can invest in automatic cannons and just sit back", but too
## easy): twelve missions, five new enemies that automatic guns can't handle alone, and
## three difficulties (DIFFICULTY). Easy plays missions 1-5 exactly as they were; 6 lost its 9-drone swarms.

## One entry per mission. "builds": what the shop offers there.
const MISSIONS := [
	{"name": "Harvest Fields", "slots": 5, "coins": 0, "free_cannon": true, "waves": 4,
		"speed": 1.0, "gap": 2.3, "count": 6, "count_step": 3, "boss": "zeppelin",
		# "builds": ["cannon", "auto"]},
		"builds": ["cannon", "auto", "civil"]},
	{"name": "Old Town", "slots": 6, "coins": 80, "free_cannon": false, "waves": 5,
		"speed": 1.15, "gap": 1.9, "count": 8, "count_step": 3, "boss": "fortress",
		# "builds": ["cannon", "auto", "crew"]},
		"builds": ["cannon", "auto", "drone", "civil", "crew"]},
	# Easier (owner 2026-12-05: "mission 3 is hard"). Was: coins 120, speed 1.3, gap 1.5, count 10.
	{"name": "Riverside City", "slots": 7, "coins": 170, "free_cannon": false, "waves": 5,
		"speed": 1.2, "gap": 1.75, "count": 8, "count_step": 3, "boss": "carrier",
		# "builds": ["cannon", "auto", "flak", "crew", "flares"]},
		"builds": ["cannon", "auto", "flak", "drone", "tower", "civil", "crew", "flares"], "roofs": 2},
	# Easier (owner 2026-12-11: "level 4 is pretty hard"; the balance bot,
	# tools/test_city_defense_balance.gd, won 6/12 here against 12/12 on missions 3 and 5).
	# Was: slots 6, coins 220, speed 1.45, gap 1.15, count 12, count_step 4.
	# Eased again (owner 2026-12-22, same words): an average player (1.2 taps a second, aim error 60, PC field)
	# won it 1/8, against 5/8 on mission 3 and 3/8 on mission 5. The drone swarms were the wall:
	# "swarm" = drones in one swarm, 4 here (was 4 + mission = 7).
	{"name": "Neon Metropolis", "slots": 7, "coins": 250, "free_cannon": false, "waves": 6,
		"speed": 1.3, "gap": 1.3, "count": 10, "count_step": 3, "boss": "dreadnought", "swarm": 4,
		# "builds": ["cannon", "auto", "flak", "sam", "crew", "flares"]},
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 3},
	# More levels (owner 2026-12-09). Balance not yet checked with the aim-bot.
	{"name": "Harbour Docks", "slots": 7, "coins": 260, "free_cannon": false, "waves": 6,
		"speed": 1.4, "gap": 1.2, "count": 11, "count_step": 4, "boss": "battleship", "ramp": 0.7,
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 3},
	# Easier start (owner 2026-12-12: "start off with a free turret or two, a lil extra cash";
	# the balance bot won 0/12 here). "free": buildings already standing when it starts.
	# Was: coins 320, no free buildings.
	{"name": "Capital Siege", "slots": 7, "coins": 420, "free_cannon": false, "waves": 7, "free": ["cannon", "auto"],
		"speed": 1.5, "gap": 1.1, "count": 12, "count_step": 4, "boss": "mothership", "ramp": 0.75, "swarm": 5,   # swarm was 9 (4 + mission), from wave 1: a wall harder than missions 7-12
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 4},
	# Six more (owner 2026-12-30: "more levels").
	{"name": "Dune Refinery", "slots": 7, "coins": 440, "free_cannon": false, "waves": 6, "free": ["cannon", "auto"],
		"speed": 1.4, "gap": 1.1, "count": 12, "count_step": 4, "boss": "scorpion", "swarm": 4,
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 4},
	{"name": "Frozen Pass", "slots": 7, "coins": 460, "free_cannon": false, "waves": 6, "free": ["cannon", "flak"],
		"speed": 1.4, "gap": 1.08, "count": 12, "count_step": 4, "boss": "iceclad", "swarm": 4,
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 4},
	{"name": "Volcano Island", "slots": 7, "coins": 480, "free_cannon": false, "waves": 7, "free": ["cannon", "auto"],
		"speed": 1.45, "gap": 1.05, "count": 13, "count_step": 4, "boss": "firehawk", "swarm": 5,
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 4},
	{"name": "Night Airport", "slots": 8, "coins": 500, "free_cannon": false, "waves": 7, "free": ["cannon", "auto"],
		"speed": 1.45, "gap": 1.0, "count": 13, "count_step": 5, "boss": "hivequeen", "swarm": 5,
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 4},
	{"name": "Rocket Coast", "slots": 8, "coins": 520, "free_cannon": false, "waves": 7, "free": ["cannon", "cannon"],
		"speed": 1.5, "gap": 0.98, "count": 13, "count_step": 5, "boss": "stormcrown", "swarm": 5, "ramp": 0.85,
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 4},
	{"name": "The Last City", "slots": 8, "coins": 560, "free_cannon": false, "waves": 8, "free": ["cannon", "cannon", "auto"],
		"speed": 1.5, "gap": 0.95, "count": 14, "count_step": 5, "boss": "leviathan", "swarm": 6,
		"builds": ["cannon", "auto", "flak", "sam", "drone", "tower", "civil", "crew", "flares"], "roofs": 4},
]

## Easy / Normal / Hard (owner 2026-12-30). Multipliers on the mission's own numbers;
## "count", "gap" and "every" grow into theirs wave by wave (ramp()): the first wave is only
## a little harder, before there are coins to answer with, the last one feels all of it.
## "count" planes in a wave, "gap" seconds between them, "speed" of everything that flies,
## "every" seconds between a plane's attacks, "boss" hit points, "escort" how rarely planes
## join the boss. "pay": the share of a plane's coins when an automatic gun shot it down
## (your own shells always earn all of it). "price": how much dearer each automatic gun
## gets for every one of its kind already standing. "extra": MIX_EXTRA flies too.
const DIFFICULTY := [
	{"name": "Easy", "count": 1.0, "gap": 1.0, "speed": 1.0, "every": 1.0, "boss": 1.0, "escort": 3.5, "pay": 1.0, "price": 0.0, "extra": false, "rage": false},
	{"name": "Normal", "count": 1.8, "gap": 0.55, "speed": 1.0, "every": 0.75, "boss": 1.8, "escort": 2.6, "pay": 0.6, "price": 0.2, "extra": true, "rage": true},
	{"name": "Hard", "count": 2.3, "gap": 0.42, "speed": 1.05, "every": 0.62, "boss": 2.5, "escort": 2.0, "pay": 0.5, "price": 0.4, "extra": true, "rage": true},
]

## Which planes each mission sends: [kind, from wave, weight].
const MIX := [
	[["duster", 1, 6], ["fighter", 2, 3]],
	[["duster", 1, 4], ["fighter", 1, 4], ["bomber", 2, 3]],
	[["fighter", 1, 4], ["bomber", 1, 3], ["heli", 2, 3], ["jet", 3, 3]],
	# Mission 4 eased (owner 2026-12-11). Was: jet from wave 1, swarm weight 2, stealth weight 3;
	# until 2026-12-22 swarms came from wave 2.
	[["fighter", 1, 3], ["bomber", 1, 2], ["heli", 1, 3], ["jet", 2, 3], ["swarm", 3, 1], ["stealth", 3, 2]],
	[["fighter", 1, 3], ["bomber", 1, 3], ["heli", 1, 4], ["jet", 2, 3], ["stealth", 3, 2]],
	[["fighter", 1, 3], ["bomber", 1, 2], ["heli", 1, 3], ["jet", 1, 3], ["swarm", 2, 2], ["stealth", 2, 3]],
	# 7 to 12 (owner 2026-12-30): each brings one of the new enemies to the front. Jammers thicken in the
	# last waves (a second row): without them, sitting back behind a good defence still won 6, 9 and 10.
	[["fighter", 1, 3], ["bomber", 1, 3], ["heli", 1, 2], ["diver", 1, 3], ["jet", 2, 2], ["ironclad", 3, 2], ["jammer", 4, 1]],
	[["fighter", 1, 3], ["bomber", 1, 2], ["ironclad", 1, 3], ["heli", 2, 3], ["jet", 2, 2], ["jammer", 3, 1]],
	[["jet", 1, 3], ["ace", 1, 3], ["bomber", 1, 3], ["diver", 2, 2], ["stealth", 3, 2], ["swarm", 3, 1], ["jammer", 4, 2]],
	[["fighter", 1, 3], ["heli", 1, 3], ["hive", 1, 2], ["swarm", 2, 1], ["ace", 2, 2], ["jammer", 3, 1], ["stealth", 3, 2], ["jammer", 5, 2]],
	[["jet", 1, 3], ["jammer", 1, 2], ["ironclad", 1, 2], ["bomber", 1, 3], ["diver", 2, 2], ["ace", 3, 2], ["stealth", 3, 2]],
	[["jet", 1, 3], ["bomber", 1, 3], ["ace", 1, 2], ["ironclad", 1, 2], ["diver", 1, 2], ["jammer", 2, 2], ["hive", 2, 2], ["stealth", 2, 2], ["swarm", 3, 1]],
]

## The new enemies join missions 1-6 too, on Normal and Hard.
const MIX_EXTRA := [
	[["diver", 3, 2]],
	[["diver", 2, 2], ["jammer", 3, 2]],
	[["jammer", 2, 1], ["ironclad", 3, 2], ["diver", 2, 1]],
	[["ace", 2, 2], ["jammer", 2, 1], ["ironclad", 3, 1]],
	[["diver", 2, 2], ["ironclad", 3, 2], ["hive", 4, 1], ["jammer", 3, 1]],
	[["ace", 2, 1], ["jammer", 3, 1], ["ironclad", 3, 1], ["hive", 4, 1], ["jammer", 5, 2]],
]

## Planes. "attack": what it drops or fires; "every": seconds between attacks.
const PLANES := {
	"duster": {"hp": 1, "speed": 70.0, "coins": 10, "attack": "bomb", "every": 4.5, "w": 46.0},
	"fighter": {"hp": 1, "speed": 125.0, "coins": 10, "attack": "missile", "every": 4.5, "w": 42.0},
	"bomber": {"hp": 3, "speed": 55.0, "coins": 20, "attack": "stick", "every": 5.0, "w": 74.0},
	"heli": {"hp": 4, "speed": 42.0, "coins": 25, "attack": "rockets", "every": 5.5, "w": 58.0},
	"jet": {"hp": 2, "speed": 190.0, "coins": 15, "attack": "homing", "every": 3.5, "w": 48.0},
	"stealth": {"hp": 4, "speed": 80.0, "coins": 30, "attack": "cluster", "every": 5.0, "w": 84.0},
	# Five that a wall of automatic guns can't handle alone (owner 2026-12-30: "just sit back
	# and watch your defences do the work, but it's too easy"):
	# Jammer: every automatic gun below it falls silent (JAM_HALF each side). Only your cannons fire there.
	"jammer": {"hp": 3, "speed": 58.0, "coins": 35, "attack": "", "every": 9.0, "w": 66.0},
	# Ironclad: light automatic shells (damage 1) bounce off. Your cannons, SAMs and upgraded guns hurt it.
	"ironclad": {"hp": 6, "speed": 46.0, "coins": 40, "attack": "stick", "every": 4.6, "w": 82.0},
	# Ace: weaves up and down, so guns that lead its flight miss it.
	"ace": {"hp": 2, "speed": 135.0, "coins": 25, "attack": "homing", "every": 4.0, "w": 44.0},
	# Diver: turns over and dives into one of your buildings (automatic guns first).
	"diver": {"hp": 2, "speed": 105.0, "coins": 20, "attack": "dive", "every": 2.6, "w": 40.0},
	# Hive: launches drones, and three more burst out when it falls.
	"hive": {"hp": 7, "speed": 36.0, "coins": 45, "attack": "drones", "every": 6.0, "w": 88.0},
}
const ARMOURED := ["ironclad", "iceclad", "leviathan"]
const AUTOMATIC := ["auto", "drone", "tower", "flak", "sam"]
## Half the width of the silent strip under a jammer, as a share of the field.
const JAM_HALF := 0.16
const DIVE_SPEED := 215.0

## Boss ships: they sweep back and forth until destroyed.
const BOSSES := {
	"zeppelin": {"hp": 36, "speed": 30.0, "coins": 150, "w": 210.0, "every": 2.4, "attacks": ["bomb", "stick"]},
	"fortress": {"hp": 60, "speed": 36.0, "coins": 200, "w": 230.0, "every": 2.1, "attacks": ["stick", "missile", "bomb"]},
	"carrier": {"hp": 75, "speed": 32.0, "coins": 260, "w": 260.0, "every": 1.8, "attacks": ["rockets", "drones", "homing"]},
	"battleship": {"hp": 160, "speed": 30.0, "coins": 380, "w": 300.0, "every": 1.3, "attacks": ["stick", "rockets", "homing", "drones"]},
	"mothership": {"hp": 200, "speed": 28.0, "coins": 450, "w": 320.0, "every": 1.2, "attacks": ["homing", "cluster", "drones", "rockets", "stick"]},
	# Mission 4's boss, eased with it (owner 2026-12-11). Was: hp 140, every 1.35.
	"dreadnought": {"hp": 130, "speed": 34.0, "coins": 350, "w": 290.0, "every": 1.6, "attacks": ["homing", "cluster", "drones", "rockets", "stick"]},
	# Missions 7-12 (owner 2026-12-30). "jam": it silences the automatic guns under it, 4 s on, 4 s off;
	# "weave": it climbs and drops as it sweeps; ARMOURED ones shrug off light automatic shells.
	"scorpion": {"hp": 170, "speed": 40.0, "coins": 420, "w": 280.0, "every": 1.5, "attacks": ["rockets", "dive", "stick", "homing"]},
	"iceclad": {"hp": 150, "speed": 26.0, "coins": 440, "w": 310.0, "every": 1.5, "attacks": ["stick", "cluster", "rockets", "missile"]},
	"firehawk": {"hp": 180, "speed": 62.0, "coins": 460, "w": 260.0, "every": 1.4, "attacks": ["cluster", "stick", "homing", "dive"], "weave": true},
	"hivequeen": {"hp": 210, "speed": 30.0, "coins": 480, "w": 300.0, "every": 1.5, "attacks": ["drones", "drones", "homing", "rockets"]},
	"stormcrown": {"hp": 220, "speed": 34.0, "coins": 500, "w": 300.0, "every": 1.4, "attacks": ["homing", "cluster", "missile", "stick"], "jam": true},
	"leviathan": {"hp": 260, "speed": 28.0, "coins": 700, "w": 350.0, "every": 1.3, "attacks": ["homing", "cluster", "drones", "rockets", "stick", "dive"], "jam": true},
}

## Damage to the city (and fire size) when it reaches the ground.
const HIT := {"bomb": 3, "missile": 3, "rocket": 2, "homing": 4, "cluster": 4, "bomblet": 2, "drone": 3, "diver": 5}
const PROJ_COINS := 1
const DRONE_COINS := 3

const CANNON_COST := 40
const CANNON_MAX := 5
const FLAK_COST := 70
const FLAK_MAX := 4
const SAM_COST := 120
const SAM_MAX := 3
## Auto cannon (owner 2026-12-04: "auto firing cannons that assist"): a smaller gun that
## leads the nearest plane and fires by itself, slower than your own cannon.
const AUTO_COST := 60
const AUTO_MAX := 4
const CREW_MAX := 3
const FLARE_COST := 15
const FLARE_MAX := 9
const SELL_BACK := 0.5
## The city's own defence system (owner 2026-12-05: "managing a city's complete
## defence system" rather than only shooting):
## Drone bay: launches a drone that hovers near the planes and shoots until its ammo
## is spent, then flies home to refill (the cooldown). Lv 2 more ammo, Lv 3 faster
## refill, Lv 4 more damage.
const DRONE_COST := 90
const DRONE_MAX := 4
## Fortified tower: a tall block with a machine-gun nest on the roof that shreds
## bombs and missiles and chips at planes; from Lv 3 it also launches its own drone.
const TOWER_COST := 110
const TOWER_MAX := 4
## Civil Defence post: slowly repairs the city, but only while nothing has hit the
## ground for CIVIL_QUIET seconds (play badly and it never gets to work).
const CIVIL_COST := 70
const CIVIL_MAX := 3
const CIVIL_QUIET := 3.0
# const BUILD_HP := {"cannon": 3, "flak": 2, "sam": 2, "auto": 2}
const BUILD_HP := {"cannon": 3, "flak": 2, "sam": 2, "auto": 2, "drone": 2, "tower": 5, "civil": 2}
## Every kind a pad can hold, in the build menu's order.
# const KINDS := ["cannon", "auto", "flak", "sam"]
const KINDS := ["cannon", "auto", "drone", "tower", "flak", "sam", "civil"]
## Fortified rooftops (owner 2026-12-09, "fortified towers", his screenshots
## circle building roofs): from Riverside City on, a mission's "roofs" fixed
## roof tops of the skyline are build pads too. Only they hold a fortified
## tower (a machine-gun nest), and anything built up there is armoured:
## FORT_HP extra hit points. Their spots come from the baked backdrop
## (place_roofs); slot "y" is the pad's floor (ground pads: the ground).
const FORT_HP := 2

const FIRE_TICK := 0.9
## Build break before each wave (owner 2026-12-11: "need more time between levels";
## ⚔ Go! still skips it). Was 9.0, then 16.0 (asked again 2026-12-22, "need more time
## between levels"). The clock also waits while a build pad's panel is open (`hold`).
const PREP_TIME := 30.0
const CITY_MAX := 100

var mission: int = 0
var difficulty: int = 1    # DIFFICULTY; set before reset()
var jams: Array = []       # Vector2(x, half width): the strips where automatic guns are silent
var seen: Array = []       # new enemies already met this mission (the screen explains each once)
var size := Vector2(720, 1000)
var ground: float = 900.0
var coins: int = 0
var earned: int = 0        # coins won this mission (the score)
var integrity: int = CITY_MAX
var wave: int = 0          # 1..waves, then waves + 1 = the boss
var state := "prep"        # prep, wave, boss, won, lost
var prep_t: float = 0.0
var to_spawn: int = 0
var spawn_t: float = 0.0
var crew: int = 0
var flares: int = 0
var n_ground: int = 0      # slots[0..n_ground) sit on the ground, the rest on roofs
var slots: Array = []      # {"x", "kind" ("" empty), "lvl", "hp", "reload", "aim", "spent"}
var planes: Array = []     # {"id", "kind", "p", "dir", "hp", "max", "t", "boss", "flash"}
var projs: Array = []      # {"kind", "p", "v", "to", "decoy"}
var shells: Array = []     # player cannon shells {"p", "to", "v", "r", "dmg"}
var sams: Array = []       # player SAM missiles {"p", "v", "target", "dmg"}
var blasts: Array = []     # {"p", "t", "dur", "r", "dmg", "hit": [ids], "kind"}
var tracers: Array = []    # flak lines {"a", "b", "t"}
var fires: Array = []      # {"x", "size", "t"}
var floats: Array = []     # {"p", "text", "t", "good"}
var flare_fx: Array = []   # {"p", "v", "t"}
var drones: Array = []     # {"slot", "p", "ammo", "fire_t", "home"(bool), "dmg"}
var quiet_t: float = 0.0   # seconds since something last hit the ground (Civil Defence)
var boss_ref = null
var helped := false        # this mission used its Continue: its coins no longer count for a record
var hold := false          # the build panel is open: the build break's clock (and Civil Defence) wait
var last_break: Dictionary = {}   # snapshot() taken as the current wave began: what Resume goes back to
var rng := RandomNumberGenerator.new()
var _next_id := 1

func reset(m: int, world: Vector2, seed_: int = -1) -> void:
	helped = false
	jams = []
	seen = []
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	mission = clampi(m, 0, MISSIONS.size() - 1)
	var md: Dictionary = MISSIONS[mission]
	slots = []
	for i in int(md.slots):
		slots.append({"x": 0.0, "kind": "", "lvl": 0, "hp": 0, "reload": 0.0, "aim": Vector2(0, -1), "spent": 0, "fort": false})
	n_ground = slots.size()
	for i in int(md.get("roofs", 0)):
		slots.append({"x": -999.0, "y": 0.0, "kind": "", "lvl": 0, "hp": 0, "reload": 0.0, "aim": Vector2(0, -1), "spent": 0, "fort": true})
	resize(world)
	place_roofs([])   # fallback spots until the screen bakes its skyline
	if md.free_cannon:
		var mid := int(md.slots) / 2
		_put(mid, "cannon")
	# Free starting buildings, spread out: the first one a third of the way in, the next two thirds.
	var free: Array = md.get("free", [])
	for k in free.size():
		var at := clampi(int(round(float(n_ground) * (k + 1) / (free.size() + 1))) , 0, n_ground - 1)
		while slots[at].kind != "" and at < n_ground - 1:
			at += 1
		if slots[at].kind == "":
			_put(at, free[k])
	coins = int(md.coins)
	earned = 0
	integrity = CITY_MAX
	wave = 0
	crew = 0
	flares = 0
	planes = []
	projs = []
	shells = []
	sams = []
	blasts = []
	tracers = []
	fires = []
	floats = []
	flare_fx = []
	drones = []
	quiet_t = 0.0
	boss_ref = null
	hold = false
	last_break = {}
	state = "prep"
	prep_t = PREP_TIME

## The mission as it stands in a build break, for Resume (STANDARDS §6.5): during a wave,
## as it stood when that wave began.
## The Continue help: the city at half strength, nothing burning, nothing falling. The attack goes on.
func revive() -> void:
	helped = true
	if not last_break.is_empty():
		last_break["helped"] = true
	integrity = 50
	fires = []
	projs = []
	state = "boss" if boss_ref != null else "wave"

func snapshot() -> Dictionary:
	if state != "prep" and not last_break.is_empty():
		return last_break
	var b: Array = []
	for s in slots:
		b.append([s.kind, int(s.lvl), int(s.spent), int(s.hp)])
	return {"mission": mission, "wave": wave, "coins": coins, "earned": earned, "city": integrity,
		"crew": crew, "flares": flares, "slots": b, "helped": helped, "difficulty": difficulty}

## Back into a saved mission, at the start of its build break. False = the save doesn't fit.
func restore(d: Dictionary, world: Vector2) -> bool:
	var m := int(d.get("mission", -1))
	var b = d.get("slots", [])
	if m < 0 or m >= MISSIONS.size() or not (b is Array):
		return false
	difficulty = clampi(int(d.get("difficulty", 0)), 0, DIFFICULTY.size() - 1)   # older saves: the old balance = Easy
	reset(m, world)
	for i in slots.size():
		var row = b[i] if i < b.size() else ["", 0, 0, 0]
		var k := str(row[0])
		if k != "" and not k in KINDS:
			k = ""
		slots[i].kind = k
		slots[i].lvl = clampi(int(row[1]), 1, max_level(k)) if k != "" else 0
		slots[i].spent = int(row[2]) if k != "" else 0
		slots[i].hp = clampi(int(row[3]), 1, max_hp(slots[i])) if k != "" else 0
	wave = clampi(int(d.get("wave", 0)), 0, waves())
	coins = maxi(0, int(d.get("coins", 0)))
	earned = maxi(0, int(d.get("earned", 0)))
	integrity = clampi(int(d.get("city", CITY_MAX)), 1, CITY_MAX)
	crew = clampi(int(d.get("crew", 0)), 0, CREW_MAX)
	flares = clampi(int(d.get("flares", 0)), 0, FLARE_MAX)
	helped = bool(d.get("helped", false))
	return true

func resize(world: Vector2) -> void:
	var old := size
	size = world
	ground = size.y - 96.0
	for i in n_ground:
		slots[i].x = size.x * (i + 0.5) / n_ground
		slots[i].y = ground
	if old.x > 0.0 and old != size:
		var k := Vector2(size.x / old.x, size.y / old.y)
		for f in fires:
			f.x *= k.x

func waves() -> int:
	return int(MISSIONS[mission].waves)

func builds() -> Array:
	return MISSIONS[mission].builds

func diff() -> Dictionary:
	return DIFFICULTY[difficulty]

## A DIFFICULTY multiplier as it stands in this wave: none of its effect in the first wave, all of it in the
## last, most of it late (the bot lost nearly all its games in waves 1-3 when it was the same all through).
## A mission's "ramp" tones it down where the mission is steep already.
func ramp(key: String) -> float:
	var k := clampf(float(wave - 1) / maxf(1.0, waves() - 1), 0.0, 1.0)
	return lerpf(1.0, float(diff()[key]), pow(k, 1.4) * float(MISSIONS[mission].get("ramp", 1.0)))

func speed_k() -> float:
	return float(MISSIONS[mission].speed) * float(diff().speed)

# ---------- shop ----------

func _put(i: int, kind: String) -> void:
	var s: Dictionary = slots[i]
	s.kind = kind
	s.lvl = 1
	s.hp = max_hp(s)
	s.reload = 0.0
	s.aim = Vector2(0, -1)

## On Normal and Hard each automatic gun of a kind costs more than the last one.
func build_cost(kind: String) -> int:
	var c := _base_cost(kind)
	if kind in AUTOMATIC and float(diff().price) > 0.0:
		var n := 0
		for s in slots:
			if s.kind == kind:
				n += 1
		c = int(round(c * (1.0 + float(diff().price) * n) / 5.0)) * 5
	return c

func _base_cost(kind: String) -> int:
	match kind:
		"cannon": return CANNON_COST
		"auto": return AUTO_COST
		"flak": return FLAK_COST
		"sam": return SAM_COST
		"drone": return DRONE_COST
		"tower": return TOWER_COST
		"civil": return CIVIL_COST
	return 0

func max_level(kind: String) -> int:
	match kind:
		"cannon": return CANNON_MAX
		"auto": return AUTO_MAX
		"flak": return FLAK_MAX
		"sam": return SAM_MAX
		"drone": return DRONE_MAX
		"tower": return TOWER_MAX
		"civil": return CIVIL_MAX
	return 1

## Price of the next level of the building in slot i (0 = maxed).
func upgrade_cost(i: int) -> int:
	var s: Dictionary = slots[i]
	if s.kind == "" or int(s.lvl) >= max_level(s.kind):
		return 0
	match s.kind:
		"cannon": return 30 * int(s.lvl)
		"auto": return 45 * int(s.lvl)
		"flak": return 50 * int(s.lvl)
		"sam": return 80 * int(s.lvl)
		"drone": return 60 * int(s.lvl)
		"tower": return 70 * int(s.lvl)
		"civil": return 60 * int(s.lvl)
	return 0

func sell_value(i: int) -> int:
	return int(float(slots[i].spent) * SELL_BACK)

## The floor of pad i's building (ground pads: the ground; roofs: the roof).
func base_y(s: Dictionary) -> float:
	return float(s.get("y", ground)) if s.get("fort", false) else ground

## Puts the rooftop pads on roof tops of the baked skyline (Vector2(x, top)):
## one per equal strip of the screen, the roof nearest the strip's middle that
## is tall enough to clear the ground pads and low enough to stay out of the sky.
func place_roofs(tops: Array) -> void:
	var n := slots.size() - n_ground
	if n <= 0:
		return
	for j in n:
		var mid := size.x * (j + 0.5) / n
		var best = null
		# Strict first, then any roof in the strip that clears the ground pads.
		for lim in [[110.0, 0.5], [70.0, 0.3]]:
			for t in tops:
				var v: Vector2 = t
				if v.y > ground - float(lim[0]) or v.y < ground * float(lim[1]) or v.x < 30.0 or v.x > size.x - 30.0:
					continue
				if absf(v.x - mid) > size.x * 0.5 / n:
					continue
				if best == null or absf(v.x - mid) < absf((best as Vector2).x - mid):
					best = v
			if best != null:
				break
		var s: Dictionary = slots[n_ground + j]
		if best == null:
			best = Vector2(mid, ground - 150.0)
		s.x = (best as Vector2).x
		s.y = (best as Vector2).y

## Full hit points of a building (fortified pads add FORT_HP).
func max_hp(s: Dictionary) -> int:
	if s.kind == "":
		return 0
	return BUILD_HP[s.kind] + int(s.lvl) / 2 + (FORT_HP if s.get("fort", false) else 0)

## Can this kind go on pad i? A fortified tower needs a fortified pad.
func allowed(i: int, kind: String) -> bool:
	if not kind in builds():
		return false
	if bool(slots[i].get("fort", false)):
		return kind != "civil"   # a first-aid post belongs in the street
	return kind != "tower"

func can_play() -> bool:
	return state in ["prep", "wave", "boss"]

func build(i: int, kind: String) -> bool:
	if not can_play() or i < 0 or i >= slots.size() or slots[i].kind != "" or not allowed(i, kind):
		return false
	var c := build_cost(kind)
	if coins < c:
		return false
	coins -= c
	_put(i, kind)
	slots[i].spent = c
	return true

func upgrade(i: int) -> bool:
	if not can_play() or i < 0 or i >= slots.size():
		return false
	var c := upgrade_cost(i)
	if c <= 0 or coins < c:
		return false
	coins -= c
	slots[i].lvl += 1
	slots[i].spent += c
	slots[i].hp = max_hp(slots[i])
	return true

func sell(i: int) -> bool:
	if not can_play() or i < 0 or i >= slots.size() or slots[i].kind == "":
		return false
	coins += sell_value(i)
	_drop_drones(i)
	slots[i].kind = ""
	slots[i].lvl = 0
	slots[i].spent = 0
	return true

func crew_cost() -> int:
	return 0 if crew >= CREW_MAX else 40 * (crew + 1)

func buy_crew() -> bool:
	var c := crew_cost()
	if not can_play() or not "crew" in builds() or c <= 0 or coins < c:
		return false
	coins -= c
	crew += 1
	return true

func buy_flare() -> bool:
	if not can_play() or not "flares" in builds() or flares >= FLARE_MAX or coins < FLARE_COST:
		return false
	coins -= FLARE_COST
	flares += 1
	return true

## The cheapest thing the shop has: the build pads pulse while you can afford it.
func cheapest() -> int:
	var best := 1 << 30
	for i in slots.size():
		var s: Dictionary = slots[i]
		if s.kind == "":
			for k in KINDS:
				if allowed(i, k):
					best = mini(best, build_cost(k))
		else:
			var u := upgrade_cost(i)
			if u > 0:
				best = mini(best, u)
	return best

func slot_at(pos: Vector2) -> int:
	for i in range(n_ground, slots.size()):
		var r: Dictionary = slots[i]
		if absf(pos.x - float(r.x)) < 34.0 and pos.y > float(r.y) - 80.0 and pos.y < float(r.y) + 22.0:
			return i
	if pos.y < ground - 70.0:
		return -1
	var w := size.x / maxf(1.0, n_ground)
	for i in n_ground:
		if absf(pos.x - slots[i].x) < w * 0.5:
			return i
	return -1

## Skip the rest of the build break.
func go() -> void:
	if state == "prep":
		prep_t = 0.0

# ---------- player weapons ----------

## Each level reloads a quarter faster (owner 2026-12-04: "upgrading should lower the
## cooldown"): 1.6 s, 1.2, 0.9, 0.68, 0.51. (Was 1.6 - 0.25 a level.)
func cannon_reload(lvl: int) -> float:
	return 1.6 * pow(0.75, lvl - 1)

func auto_reload(lvl: int) -> float:
	return 2.6 * pow(0.78, lvl - 1)

func cannon_radius(lvl: int) -> float:
	return 46.0 + 9.0 * (lvl - 1)

func cannon_damage(lvl: int) -> int:
	return [1, 1, 2, 2, 3][clampi(lvl, 1, 5) - 1]

func drone_ammo(lvl: int) -> int:
	return 6 if lvl < 2 else 10

func drone_refill(lvl: int) -> float:
	return 9.0 if lvl < 3 else 5.5

func drone_damage(lvl: int) -> int:
	return 2 if lvl >= 4 else 1

func tower_reload(lvl: int) -> float:
	return 0.55 * pow(0.82, lvl - 1)

func tower_range(lvl: int) -> float:
	return 240.0 + 30.0 * lvl

## Seconds per +1% city repair for one Civil Defence post.
func civil_every(lvl: int) -> float:
	return [5.0, 3.6, 2.6][clampi(lvl, 1, 3) - 1]

func flak_range(lvl: int) -> float:
	return 200.0 + 35.0 * lvl

## Tap the sky: the ready cannon nearest the tap fires a shell there.
func fire(at: Vector2) -> bool:
	if not state in ["wave", "boss", "prep"] or at.y > ground - 40.0:
		return false
	var best := -1
	var best_d := INF
	for i in slots.size():
		var s: Dictionary = slots[i]
		if s.kind == "cannon" and float(s.reload) <= 0.0:
			var d := absf(float(s.x) - at.x)
			if d < best_d:
				best_d = d
				best = i
	if best < 0:
		return false
	var s: Dictionary = slots[best]
	var lvl: int = s.lvl
	s.reload = cannon_reload(lvl)
	var from := Vector2(s.x, base_y(s) - 30.0)
	s.aim = (at - from).normalized()
	var sp := 650.0 + 90.0 * (lvl - 1)
	shells.append({"p": from + s.aim * 22.0, "to": at, "v": s.aim * sp, "r": cannon_radius(lvl), "dmg": cannon_damage(lvl)})
	return true

## Flares: every missile in the air turns away after a decoy and blows up there.
func use_flare() -> bool:
	if not can_play() or flares <= 0:
		return false
	var n := 0
	for p in projs:
		if p.kind in ["missile", "homing", "rocket"] and p.decoy == null:
			n += 1
			var d: Vector2 = p.p + Vector2(rng.randf_range(-70, 70), rng.randf_range(-90, -30))
			d.y = maxf(d.y, 20.0)
			p.decoy = d
			flare_fx.append({"p": d, "v": Vector2(rng.randf_range(-20, 20), 30), "t": 2.0})
	if n == 0:
		return false
	flares -= 1
	return true

func missiles_in_air() -> int:
	var n := 0
	for p in projs:
		if p.kind in ["missile", "homing", "rocket"] and p.decoy == null:
			n += 1
	return n

# ---------- waves ----------

func _start_wave(ev: Array) -> void:
	wave += 1
	if wave > waves():
		state = "boss"
		var b: Dictionary = BOSSES[MISSIONS[mission].boss]
		var dir := 1 if rng.randf() < 0.5 else -1
		var plane := _make_plane(MISSIONS[mission].boss, Vector2(-b.w * 0.6 if dir > 0 else size.x + b.w * 0.6, ground * 0.2), dir, true)
		plane.hp = int(round(plane.hp * float(diff().boss)))
		plane.max = plane.hp
		boss_ref = plane
		spawn_t = 4.0
		ev.append(["boss"])
		return
	state = "wave"
	var md: Dictionary = MISSIONS[mission]
	to_spawn = int(round((int(md.count) + int(md.count_step) * (wave - 1)) * ramp("count")))
	spawn_t = 0.8
	ev.append(["wave", wave])

func _gap() -> float:
	var g := float(MISSIONS[mission].gap) * ramp("gap") * (1.0 - 0.07 * (wave - 1))
	return maxf(0.45 * ramp("gap"), g) * rng.randf_range(0.7, 1.3)

func _pick_kind() -> String:
	var pool: Array = []
	var total := 0
	var mix: Array = MIX[mission]
	if bool(diff().extra) and mission < MIX_EXTRA.size():
		mix = mix + MIX_EXTRA[mission]
	for e in mix:
		if wave >= int(e[1]) or state == "boss":
			pool.append(e)
			total += int(e[2])
	var r := rng.randi_range(1, maxi(1, total))
	for e in pool:
		r -= int(e[2])
		if r <= 0:
			return e[0]
	return "duster"

func _spawn_one() -> void:
	var kind := _pick_kind()
	if kind == "swarm":
		for k in int(MISSIONS[mission].get("swarm", 4 + mission)):
			var p := Vector2(rng.randf_range(0.1, 0.9) * size.x, -10.0 - k * 26.0)
			_add_proj("drone", p, _target())
		return
	var dir := 1 if rng.randf() < 0.5 else -1
	var y := rng.randf_range(0.07, 0.38) * ground
	if kind == "ace":
		y = rng.randf_range(0.14, 0.34) * ground   # room to weave
	_make_plane(kind, Vector2(-40.0 if dir > 0 else size.x + 40.0, y), dir, false)

func _make_plane(kind: String, p: Vector2, dir: int, boss: bool) -> Dictionary:
	var d: Dictionary = BOSSES[kind] if boss else PLANES[kind]
	var plane := {"id": _next_id, "kind": kind, "p": p, "dir": dir, "hp": int(d.hp), "max": int(d.hp),
		"t": rng.randf_range(0.6, 1.4) * float(d.every), "boss": boss, "flash": 0.0, "w": float(d.w), "wob": fmod(_next_id * 2.4, TAU), "rage": false, "dive": null}
	_next_id += 1
	planes.append(plane)
	return plane

## A spot on the ground: a building half the time, else somewhere in town.
func _target() -> Vector2:
	var built: Array = []
	for s in slots:
		if s.kind != "":
			built.append(s)
	if not built.is_empty() and rng.randf() < 0.45:
		var s: Dictionary = built[rng.randi_range(0, built.size() - 1)]
		return Vector2(float(s.x) + rng.randf_range(-8, 8), ground)
	return Vector2(rng.randf_range(0.04, 0.96) * size.x, ground)

func _add_proj(kind: String, p: Vector2, to: Vector2, v: Vector2 = Vector2.ZERO) -> void:
	var k := speed_k()
	if v == Vector2.ZERO:
		var sp: float = {"missile": 160.0, "rocket": 220.0, "homing": 150.0, "drone": 115.0}.get(kind, 60.0)
		v = (to - p).normalized() * sp * k if kind in ["missile", "rocket", "homing", "drone"] else Vector2(0, 30)
	projs.append({"kind": kind, "p": p, "v": v, "to": to, "decoy": null, "wob": rng.randf() * TAU})

func _attack(plane: Dictionary, what: String) -> void:
	var p: Vector2 = plane.p + Vector2(0, 12)
	var fwd: float = float(plane.dir) * (PLANES[plane.kind].speed if not plane.boss else BOSSES[plane.kind].speed) * speed_k()
	match what:
		"bomb":
			_add_proj("bomb", p, Vector2.ZERO, Vector2(fwd * 0.6, 20))
		"stick":
			for k in 3:
				_add_proj("bomb", p + Vector2(k * 18 - 18, k * 6), Vector2.ZERO, Vector2(fwd * 0.6, 20 + k * 10))
		"missile":
			_add_proj("missile", p, _target())
		"rockets":
			var to := _target()
			for k in 3:
				_add_proj("rocket", p, to + Vector2((k - 1) * 40, 0))
		"homing":
			_add_proj("homing", p, _target())
		"cluster":
			_add_proj("cluster", p, Vector2.ZERO, Vector2(fwd * 0.5, 30))
		"drones":
			for k in 3:
				_add_proj("drone", p + Vector2((k - 1) * 20, 0), _target())
		"dive":
			if plane.boss:   # a boss sends one out
				var d := _make_plane("diver", p + Vector2(0, 20), int(plane.dir), false)
				d.dive = _dive_target()
			else:
				plane.dive = _dive_target()

## Where a diver comes down: an automatic gun if there is one, else any building, else the town.
func _dive_target() -> Vector2:
	var guns: Array = []
	var others: Array = []
	for s in slots:
		if s.kind in AUTOMATIC:
			guns.append(s)
		elif s.kind != "":
			others.append(s)
	var pool: Array = guns if not guns.is_empty() else others
	if pool.is_empty():
		return Vector2(rng.randf_range(0.1, 0.9) * size.x, ground)
	return Vector2(float(pool[rng.randi_range(0, pool.size() - 1)].x), ground)

## Is an automatic gun at x silenced by a jammer?
func jammed(x: float) -> bool:
	for j in jams:
		if absf(x - j.x) < j.y:
			return true
	return false

func _find_jams() -> void:
	jams = []
	for p in planes:
		if p.p.x < 0.0 or p.p.x > size.x:
			continue
		if p.kind == "jammer":
			jams.append(Vector2(p.p.x, size.x * JAM_HALF))
		elif p.boss and bool(BOSSES[p.kind].get("jam", false)) and fmod(float(p.wob), 8.0) < 4.0:
			jams.append(Vector2(p.p.x, size.x * JAM_HALF))

## Armour: a light automatic hit does nothing.
func bounces(kind: String, dmg: int) -> bool:
	return dmg < 2 and kind in ARMOURED

# ---------- one frame ----------

## Events: ["shot"], ["boom", pos, big], ["plane_down", kind, pos], ["proj_down"],
## ["hit", pos], ["lost_building", i], ["wave", n], ["wave_clear", n, bonus],
## ["boss"], ["won", bonus], ["lost"], ["drain"], ["new_kind", kind], ["clink"], ["rage"].
func step(dt: float) -> Array:
	var ev: Array = []
	_step_fx(dt, ev)
	if not can_play():
		return ev
	for s in slots:
		if s.kind != "":
			s.reload = maxf(0.0, float(s.reload) - dt)
	match state:
		"prep":
			if not hold:
				prep_t -= dt
			if prep_t <= 0.0:
				last_break = snapshot()
				_start_wave(ev)
		"wave":
			if to_spawn > 0:
				spawn_t -= dt
				if spawn_t <= 0.0:
					spawn_t = _gap()
					_spawn_one()
					to_spawn -= 1
		"boss":
			spawn_t -= dt
			if spawn_t <= 0.0 and boss_ref != null:
				spawn_t = _gap() * float(diff().escort)
				_spawn_one()
	_step_planes(dt, ev)
	_find_jams()
	_step_projs(dt, ev)
	_step_shells(dt, ev)
	_step_auto(dt, ev)
	_step_defence(dt, ev)
	_step_blasts(dt, ev)
	if integrity <= 0:
		integrity = 0
		state = "lost"
		ev.append(["lost"])
		return ev
	if state == "wave" and to_spawn == 0 and planes.is_empty() and projs.is_empty():
		var bonus := 15 * wave
		coins += bonus
		earned += bonus
		for s in slots:
			if s.kind != "":
				s.hp = max_hp(s)
		ev.append(["wave_clear", wave, bonus])
		state = "prep"
		prep_t = PREP_TIME
	elif state == "boss" and boss_ref == null:
		for p in planes:
			_plane_down(p, ev)
		planes = []
		for p in projs:
			ev.append(["boom", p.p, false])
		projs = []
		var bonus := integrity * 2
		coins += bonus
		earned += bonus
		state = "won"
		ev.append(["won", bonus])
	return ev

func _step_fx(dt: float, ev: Array) -> void:
	for b in blasts:
		b.t += dt
	blasts = blasts.filter(func(b): return b.t < b.dur)
	for t in tracers:
		t.t -= dt
	tracers = tracers.filter(func(t): return t.t > 0.0)
	for f in floats:
		f.t -= dt
		f.p.y -= 34.0 * dt
	floats = floats.filter(func(f): return f.t > 0.0)
	for f in flare_fx:
		f.t -= dt
		f.p += f.v * dt
	flare_fx = flare_fx.filter(func(f): return f.t > 0.0)
	if state == "won":
		return
	var keep: Array = []
	for f in fires:
		f.t += dt
		if f.t >= FIRE_TICK:
			f.t -= FIRE_TICK
			if coins > 0:
				coins -= 1
				floats.append({"p": Vector2(f.x + rng.randf_range(-8, 8), ground - 18.0 - f.size * 3.0), "text": "-1", "t": 1.0, "good": false})
				ev.append(["drain"])
			f.size -= 1 + crew
		if f.size > 0:
			keep.append(f)
	fires = keep

func _step_planes(dt: float, ev: Array) -> void:
	var keep: Array = []
	for p in planes:
		p.flash = maxf(0.0, float(p.flash) - dt)
		var d: Dictionary = BOSSES[p.kind] if p.boss else PLANES[p.kind]
		var sp := float(d.speed) * speed_k()
		p.wob += dt
		if p.kind in ["jammer", "ironclad", "ace", "diver", "hive"] and not p.kind in seen and p.p.x > 0.0 and p.p.x < size.x:
			seen.append(p.kind)
			ev.append(["new_kind", p.kind])
		if p.dive != null:
			p.p = p.p.move_toward(p.dive, DIVE_SPEED * speed_k() * dt)
			if p.p.y >= ground - 6.0:
				_hit_ground({"p": p.p, "kind": "diver"}, ev)
				continue
			keep.append(p)
			continue
		p.p.x += float(p.dir) * sp * dt
		if p.kind == "ace":
			p.p.y = maxf(30.0, p.p.y + cos(p.wob * 4.2) * 200.0 * dt)
		elif p.boss and bool(d.get("weave", false)):
			p.p.y += cos(p.wob * 1.1) * 60.0 * dt
		if p.boss and not p.rage and bool(diff().rage) and p.hp * 2 < p.max:
			p.rage = true
			ev.append(["rage"])
		if p.kind == "heli":
			p.p.y += sin(p.p.x * 0.03) * 12.0 * dt
		if p.boss:
			var half := float(p.w) * 0.5
			if p.dir > 0 and p.p.x > size.x - half * 0.4:
				p.dir = -1
			elif p.dir < 0 and p.p.x < half * 0.4:
				p.dir = 1
		p.t -= dt
		var over_town: bool = p.p.x > size.x * 0.06 and p.p.x < size.x * 0.94
		if p.t <= 0.0 and over_town:
			p.t = float(d.every) * ramp("every") * rng.randf_range(0.8, 1.2) / (1.0 + 0.05 * (wave - 1))
			if p.rage:
				p.t *= 0.65   # under half its strength a boss fires faster
			if p.boss:
				var atk: Array = d.attacks
				_attack(p, atk[rng.randi_range(0, atk.size() - 1)])
			else:
				_attack(p, d.attack)
		if not p.boss and (p.p.x < -90.0 or p.p.x > size.x + 90.0):
			continue
		keep.append(p)
	planes = keep

func _step_projs(dt: float, ev: Array) -> void:
	var keep: Array = []
	for p in projs:
		match p.kind:
			"bomb", "cluster", "bomblet":
				p.v.y += 240.0 * dt
				p.v.x *= 1.0 - 0.3 * dt
			"homing":
				var goal: Vector2 = p.decoy if p.decoy != null else p.to
				var want: Vector2 = (goal - p.p).normalized() * p.v.length()
				p.v = p.v.lerp(want, minf(1.0, 2.2 * dt))
			"drone":
				p.wob += dt * 6.0
				var goal2: Vector2 = p.to
				p.v = (goal2 - p.p).normalized() * p.v.length() + Vector2(cos(p.wob) * 40.0, 0)
			_:
				if p.decoy != null:
					var want2: Vector2 = (p.decoy - p.p).normalized() * p.v.length()
					p.v = p.v.lerp(want2, minf(1.0, 4.0 * dt))
		p.p += p.v * dt
		if p.decoy != null and p.p.distance_to(p.decoy) < 14.0:
			_proj_down(p, ev)
			continue
		if p.kind == "cluster" and p.p.y > ground * 0.55:
			for k in 4:
				_add_proj("bomblet", p.p, Vector2.ZERO, Vector2(p.v.x * 0.5 + (k - 1.5) * 50.0, p.v.y * 0.6))
			ev.append(["boom", p.p, false])
			blasts.append({"p": p.p, "t": 0.0, "dur": 0.4, "r": 18.0, "dmg": 0, "hit": [], "kind": "enemy"})
			continue
		if p.p.y >= ground - 4.0:
			_hit_ground(p, ev)
			continue
		if p.p.x < -60.0 or p.p.x > size.x + 60.0:
			continue
		keep.append(p)
	projs = keep

func _hit_ground(p: Dictionary, ev: Array) -> void:
	var at := Vector2(p.p.x, ground)
	var dmg: int = HIT.get(p.kind, 4)
	integrity -= dmg
	quiet_t = 0.0
	ev.append(["hit", at])
	blasts.append({"p": at, "t": 0.0, "dur": 0.7, "r": 34.0, "dmg": 0, "hit": [], "kind": "ground"})
	var merged := false
	for f in fires:
		if absf(f.x - at.x) < 30.0:
			f.size = mini(16, f.size + dmg + 2)
			merged = true
			break
	if not merged:
		fires.append({"x": at.x, "size": dmg + 2, "t": 0.0})
	for i in slots.size():
		var s: Dictionary = slots[i]
		if s.kind != "" and absf(float(s.x) - at.x) < 26.0:
			s.hp -= 2 if p.kind == "diver" else 1
			if s.hp <= 0:
				_drop_drones(i)
				s.kind = ""
				s.lvl = 0
				s.spent = 0
				ev.append(["lost_building", i])

func _proj_down(p: Dictionary, ev: Array) -> void:
	var c := DRONE_COINS if p.kind == "drone" else PROJ_COINS
	_coin(c, p.p)
	ev.append(["proj_down"])
	blasts.append({"p": p.p, "t": 0.0, "dur": 0.45, "r": 22.0, "dmg": 0, "hit": [], "kind": "chain"})

## `auto`: an automatic gun did it, which on Normal and Hard pays only part of the coins.
func _plane_down(p: Dictionary, ev: Array, auto: bool = false) -> void:
	var d: Dictionary = BOSSES[p.kind] if p.boss else PLANES[p.kind]
	_coin(ceili(int(d.coins) * (float(diff().pay) if auto and not p.boss else 1.0)), p.p)
	if p.kind == "hive":
		for k in 3:
			_add_proj("drone", p.p + Vector2((k - 1) * 24, 0), _target())
	ev.append(["plane_down", p.kind, p.p])
	ev.append(["boom", p.p, true])
	blasts.append({"p": p.p, "t": 0.0, "dur": 1.0 if p.boss else 0.7, "r": 120.0 if p.boss else 40.0, "dmg": 0, "hit": [], "kind": "enemy"})
	if p.boss:
		boss_ref = null

func _coin(n: int, at: Vector2) -> void:
	coins += n
	earned += n
	floats.append({"p": at + Vector2(0, -16), "text": "+%d" % n, "t": 1.1, "good": true})

func _step_shells(dt: float, ev: Array) -> void:
	var keep: Array = []
	for s in shells:
		var stp: Vector2 = s.v * dt
		if s.p.distance_to(s.to) <= stp.length():
			blasts.append({"p": s.to, "t": 0.0, "dur": 0.7, "r": s.r, "dmg": s.dmg, "hit": [], "kind": "player", "auto": s.get("auto", false)})
			ev.append(["boom", s.to, false])
			continue
		s.p += stp
		keep.append(s)
	shells = keep
	var keep2: Array = []
	for m in sams:
		var t = m.target
		if t != null and planes.has(t):
			var want: Vector2 = (t.p - m.p).normalized() * 380.0
			m.v = m.v.lerp(want, minf(1.0, 3.5 * dt))
		m.p += m.v * dt
		var hit := false
		for p in planes:
			if absf(p.p.x - m.p.x) < float(p.w) * 0.5 and absf(p.p.y - m.p.y) < (40.0 if p.boss else 16.0):
				blasts.append({"p": m.p, "t": 0.0, "dur": 0.6, "r": 40.0, "dmg": m.dmg, "hit": [], "kind": "player", "auto": true})
				ev.append(["boom", m.p, false])
				hit = true
				break
		if hit or m.p.y < -40.0 or m.p.x < -40.0 or m.p.x > size.x + 40.0:
			continue
		keep2.append(m)
	sams = keep2

## Flak guns, auto cannons and SAM launchers fire on their own.
func _step_auto(_dt: float, ev: Array) -> void:
	for s in slots:
		if s.kind in ["auto", "flak", "sam"] and jammed(float(s.x)):
			continue   # a jammer overhead
		if s.kind == "auto" and float(s.reload) <= 0.0 and not planes.is_empty():
			var from3 := Vector2(s.x, base_y(s) - 30.0)
			var tgt = null
			var td := INF
			for p in planes:
				if bounces(p.kind, 1 if int(s.lvl) < 3 else 2):
					continue   # it knows its shells would bounce off
				var d3: float = from3.distance_to(p.p)
				if d3 < td:
					td = d3
					tgt = p
			if tgt != null:
				var lvl3: int = s.lvl
				var sp3 := 560.0 + 60.0 * (lvl3 - 1)
				# Lead the plane: where it will be when the shell gets there.
				var to: Vector2 = tgt.p + Vector2(float(tgt.dir) * float((BOSSES if tgt.boss else PLANES)[tgt.kind].speed) * speed_k(), 0) * (td / sp3)
				to.y = minf(to.y, ground - 60.0)
				s.reload = auto_reload(lvl3)
				s.aim = (to - from3).normalized()
				shells.append({"p": from3 + s.aim * 18.0, "to": to, "v": s.aim * sp3, "r": 30.0 + 6.0 * (lvl3 - 1), "dmg": 1 if lvl3 < 3 else 2, "auto": true})
				ev.append(["auto"])
		elif s.kind == "flak" and float(s.reload) <= 0.0:
			var from := Vector2(s.x, base_y(s) - 26.0)
			var rng_r := flak_range(s.lvl)
			var best = null
			var best_d := rng_r
			for p in projs:
				var d: float = from.distance_to(p.p)
				if d < best_d:
					best_d = d
					best = p.p + p.v * 0.12
			if best == null:
				for p in planes:
					var d2: float = from.distance_to(p.p)
					if d2 < best_d:
						best_d = d2
						best = p.p + Vector2(float(p.dir) * 20.0, 0)
			if best != null:
				s.reload = 1.1 - 0.18 * (int(s.lvl) - 1)
				s.aim = (best - from).normalized()
				tracers.append({"a": from, "b": best, "t": 0.12})
				blasts.append({"p": best, "t": 0.0, "dur": 0.4, "r": 24.0 + 3.0 * int(s.lvl), "dmg": 1, "hit": [], "kind": "flak", "auto": true})
				ev.append(["flak"])
		elif s.kind == "sam" and float(s.reload) <= 0.0 and not planes.is_empty():
			var target = planes[0]
			for p in planes:
				if p.boss or int(p.hp) > int(target.hp):
					target = p
					if p.boss:
						break
			s.reload = 4.5 - 0.8 * (int(s.lvl) - 1)
			var from2 := Vector2(s.x, base_y(s) - 30.0)
			sams.append({"p": from2, "v": Vector2(0, -260), "target": target, "dmg": 3 + 2 * (int(s.lvl) - 1)})
			ev.append(["sam"])

# ---------- the city's defence system (owner 2026-12-05) ----------

func _drop_drones(i: int) -> void:
	drones = drones.filter(func(d): return int(d.slot) != i)

func _has_drone(i: int) -> bool:
	for d in drones:
		if int(d.slot) == i:
			return true
	return false

## The nearest bomb / missile or plane to `from` within `reach` (projectiles first).
func _nearest_threat(from: Vector2, reach: float):
	var best = null
	var bd := reach
	for p in projs:
		var d: float = from.distance_to(p.p)
		if d < bd:
			bd = d
			best = p
	if best != null:
		return best
	for p in planes:
		var d2: float = from.distance_to(p.p)
		if d2 < bd:
			bd = d2
			best = p
	return best

## One bullet: a projectile is shot down, a plane loses `dmg`.
func _bullet(from: Vector2, t: Dictionary, dmg: int, ev: Array) -> void:
	tracers.append({"a": from, "b": t.p, "t": 0.08})
	if projs.has(t):
		projs.erase(t)
		_proj_down(t, ev)
	elif planes.has(t):
		if bounces(t.kind, dmg):
			ev.append(["clink", t.p])
			return
		t.hp -= dmg
		t.flash = 0.12
		if int(t.hp) <= 0:
			planes.erase(t)
			_plane_down(t, ev, true)

func _step_defence(dt: float, ev: Array) -> void:
	quiet_t += dt
	var busy := not planes.is_empty() or not projs.is_empty()
	for i in slots.size():
		var s: Dictionary = slots[i]
		match s.kind:
			"civil":
				if hold and state == "prep":
					pass   # the break's clock waits, so the repair does too (no free healing with the panel open)
				elif quiet_t >= CIVIL_QUIET and integrity < CITY_MAX and state != "won":
					if float(s.reload) <= 0.0:
						s.reload = civil_every(s.lvl)
						integrity += 1
						floats.append({"p": Vector2(float(s.x), ground - 60.0), "text": "+1%", "t": 1.0, "good": true})
						ev.append(["repair"])
				else:
					s.reload = maxf(float(s.reload), 0.5)
			"drone", "tower":
				if s.kind == "tower" and float(s.get("mg", 0.0)) <= 0.0 and not jammed(float(s.x)):
					var top := Vector2(float(s.x), base_y(s) - (20.0 if s.fort else 92.0))
					var t = _nearest_threat(top, tower_range(s.lvl))
					if t != null:
						s.mg = tower_reload(s.lvl)
						s.aim = (t.p - top).normalized()
						_bullet(top, t, 1, ev)
						ev.append(["mg"])
				if s.kind == "tower":
					s.mg = maxf(0.0, float(s.get("mg", 0.0)) - dt)
				var bay: bool = s.kind == "drone" or int(s.lvl) >= 3
				if bay and busy and float(s.reload) <= 0.0 and not _has_drone(i):
					var lv: int = s.lvl if s.kind == "drone" else 1
					var home := Vector2(float(s.x), base_y(s) - (96.0 if s.kind == "tower" and not s.fort else 20.0))
					drones.append({"slot": i, "p": home, "ammo": drone_ammo(lv), "fire_t": 0.6,
						"home": false, "dmg": drone_damage(lv), "base": home})
					ev.append(["drone_out"])
	var keep: Array = []
	for d in drones:
		var s2: Dictionary = slots[int(d.slot)]
		if d.home or int(d.ammo) <= 0 or (planes.is_empty() and projs.is_empty()):
			d.home = true
			var to: Vector2 = d.base
			d.p = d.p.move_toward(to, 220.0 * dt)
			if d.p.distance_to(to) < 4.0:
				# Landed: refill (the cooldown) and wait.
				var lv2: int = s2.lvl if s2.kind == "drone" else 1
				s2.reload = drone_refill(lv2) if int(d.ammo) <= 0 else 1.0
				continue
			keep.append(d)
			continue
		# Hover beneath the nearest plane (or near the lowest threat) and shoot.
		var t = _nearest_threat(d.p, 2000.0)
		if t != null:
			var goal: Vector2 = t.p + Vector2(0, 80.0)
			goal.y = clampf(goal.y, 60.0, ground - 120.0)
			d.p = d.p.move_toward(goal, 170.0 * dt)
		d.fire_t -= dt
		if d.fire_t <= 0.0 and not jammed(d.p.x):
			var t2 = _nearest_threat(d.p, 230.0)
			if t2 != null:
				d.fire_t = 0.45
				d.ammo -= 1
				_bullet(d.p, t2, int(d.dmg), ev)
				ev.append(["mg"])
		keep.append(d)
	drones = keep

func _step_blasts(_dt: float, ev: Array) -> void:
	var new_blasts: Array = []
	for b in blasts:
		if b.kind == "ground":
			continue
		var r := blast_radius(b)
		# Bombs, missiles and drones caught in any of our blasts (or a chain).
		if b.kind != "enemy":
			var keep: Array = []
			for p in projs:
				if p.p.distance_to(b.p) < r + 4.0:
					_coin(DRONE_COINS if p.kind == "drone" else PROJ_COINS, p.p)
					ev.append(["proj_down"])
					new_blasts.append({"p": p.p, "t": 0.0, "dur": 0.45, "r": 22.0, "dmg": 0, "hit": [], "kind": "chain"})
				else:
					keep.append(p)
			projs = keep
		if int(b.dmg) > 0:
			var alive: Array = []
			for p in planes:
				var hit_it := false
				if not b.hit.has(p.id):
					var dx := maxf(0.0, absf(p.p.x - b.p.x) - float(p.w) * 0.5)
					var dy := maxf(0.0, absf(p.p.y - b.p.y) - (30.0 if p.boss else 8.0))
					if Vector2(dx, dy).length() < r:
						b.hit.append(p.id)
						if b.get("auto", false) and bounces(p.kind, int(b.dmg)):
							ev.append(["clink", p.p])
						else:
							hit_it = true
							p.hp -= int(b.dmg)
							p.flash = 0.15
				if hit_it and p.hp <= 0:
					_plane_down(p, ev, b.get("auto", false))
				else:
					alive.append(p)
			planes = alive
	blasts.append_array(new_blasts)

func blast_radius(b: Dictionary) -> float:
	var k: float = clampf(b.t / b.dur, 0.0, 1.0)
	return float(b.r) * sin(minf(1.0, k * 1.6) * PI * 0.5) if k < 0.62 else float(b.r) * (1.0 - (k - 0.62) / 0.38 * 0.35)

## Fire size total (for the HUD's "burning" warning).
func burning() -> int:
	var n := 0
	for f in fires:
		n += int(f.size)
	return n

## The 🏙 help: repairs the city and puts out every fire.
func emergency_repair() -> void:
	integrity = mini(CITY_MAX, integrity + 25)
	fires = []

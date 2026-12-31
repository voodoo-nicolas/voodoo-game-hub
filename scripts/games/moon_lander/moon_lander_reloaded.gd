extends "res://scripts/games/moon_lander/moon_lander_engine.gd"

## Moon Lander RELOADED: the flight rules on a world three screens wide and two screens
## tall, followed by a camera. Every level is a fixed map (seeded by its number, so level 7
## is always the same level 7) built from one of six landscape kinds, and the drops get
## deeper as the levels go up: rolling hills, a canyon, mesas, spires, a crater field and a
## ridge staircase. The ×5 pad sits at the lowest point, the ×2 pad on the highest.
##
## 2026-12-29 (owner: "new abilities, new modes, make it a good, complete game"; Classic stays
## as it was): this file is still pure rules, no pictures. It knows
##  - MODES: campaign (64 missions, stars), expedition (the old endless run: 3 landers, score),
##    rescue (against the clock), race (gates, a time), daily (one map a day, same for all);
##  - MISSIONS: land, precision, collect, rescue, cargo, race, fuel (what `goal()` points at);
##  - a hull: scrapes and hard touchdowns cost hull instead of the whole lander;
##  - three abilities with charges: boost, shield, hover;
##  - what each world throws at you: meteors, dust whirls, geysers, lava, a moving barge,
##    gravity wells, gas, lightning. All of it follows from `clock`, so a map plays the same
##    way each time.
## `events` is what happened since the last look (sounds, sparks); whoever draws empties it.

const Ships = preload("res://scripts/games/moon_lander/moon_lander_ships.gd")

const KINDS := ["Hills", "Canyon", "Mesas", "Spires", "Craters", "Staircase"]

## Worlds: LEVELS_PER_WORLD levels each, harder world by world (gravity, wind,
## deeper landscapes, less fuel). After the last world the tour starts again
## one "lap" harder. g = gravity factor, wind = strongest side push (units/s²),
## body = what hangs in the sky, ridges = far → near background ridge colours.
const LEVELS_PER_WORLD := 8
const WORLDS := [
	{"name": "The Moon", "g": 1.0, "wind": 0.0, "kinds": ["Hills", "Craters", "Hills", "Mesas", "Craters", "Canyon", "Craters", "Staircase"],
		"sky": ["02030a", "0d1330"], "rock": ["9a96a8", "221f2e"], "rim": "e8e6f2", "ridges": ["1d2142", "1a1d38", "171a30", "121426"],
		"haze": "3a4a8a", "nebula": "3b3f9a", "body": "earth", "jag": 0.3},
	{"name": "Mars", "g": 1.05, "wind": 5.0, "kinds": ["Hills", "Canyon", "Mesas", "Canyon", "Craters", "Mesas", "Staircase", "Canyon"],
		"sky": ["1a0a08", "6b3020"], "rock": ["c0643a", "3a140c"], "rim": "ffb48a", "ridges": ["5a2a1e", "4a2016", "3a1810", "2a100a"],
		"haze": "d07040", "nebula": "8a3020", "body": "moons", "jag": 0.5},
	{"name": "Ice Moon", "g": 0.95, "wind": 3.0, "kinds": ["Spires", "Hills", "Craters", "Spires", "Canyon", "Spires", "Mesas", "Spires"],
		"sky": ["020814", "123a5a"], "rock": ["cfe6f5", "2a4a66"], "rim": "ffffff", "ridges": ["2a5478", "22476a", "1a3a58", "122c46"],
		"haze": "7ac8ff", "nebula": "2a8acc", "body": "ringed", "jag": 0.8},
	{"name": "Lava World", "g": 1.15, "wind": 7.0, "kinds": ["Canyon", "Spires", "Craters", "Staircase", "Canyon", "Craters", "Spires", "Canyon"],
		"sky": ["0a0204", "5a1006"], "rock": ["4a3a3a", "120808"], "rim": "ff7a2a", "ridges": ["4a1408", "3a1006", "2a0c06", "1a0804"],
		"haze": "ff5a1a", "nebula": "aa2a10", "body": "sun", "jag": 0.9, "lava": true},
	{"name": "Dune World", "g": 1.2, "wind": 12.0, "kinds": ["Hills", "Staircase", "Mesas", "Hills", "Canyon", "Staircase", "Mesas", "Hills"],
		"sky": ["1a1206", "c08a4a"], "rock": ["e0b070", "5a3a18"], "rim": "fff0c8", "ridges": ["b07a40", "a06a34", "8a5a2a", "70461e"],
		"haze": "ffd090", "nebula": "e0a050", "body": "twin_suns", "jag": 0.1},
	{"name": "Crystal World", "g": 1.25, "wind": 9.0, "kinds": ["Spires", "Craters", "Spires", "Mesas", "Spires", "Canyon", "Staircase", "Spires"],
		"sky": ["08021a", "3a1a6a"], "rock": ["b08aff", "2a1250"], "rim": "f0d8ff", "ridges": ["4a2a8a", "3c2276", "2e1a60", "20124a"],
		"haze": "c08aff", "nebula": "ff4ad0", "body": "giant", "jag": 1.0},
	{"name": "Toxic World", "g": 1.35, "wind": 15.0, "kinds": ["Craters", "Canyon", "Mesas", "Craters", "Staircase", "Canyon", "Craters", "Spires"],
		"sky": ["020a04", "1e4a14"], "rock": ["7a9a3a", "1a2a0a"], "rim": "d8ff6a", "ridges": ["2e5a1a", "264c16", "1e3e12", "16300c"],
		"haze": "9aff3a", "nebula": "3aff8a", "body": "moons", "jag": 0.6},
	{"name": "Storm Moon", "g": 1.45, "wind": 20.0, "kinds": ["Canyon", "Spires", "Staircase", "Craters", "Mesas", "Spires", "Canyon", "Staircase"],
		"sky": ["020206", "1a2238"], "rock": ["6a7080", "14161e"], "rim": "c8e0ff", "ridges": ["2a3248", "22293c", "1a2030", "121620"],
		"haze": "8aa0d0", "nebula": "4a6aff", "body": "ringed", "jag": 0.7},
]

var clock := 0.0              # flight time on this map (wind gusts)
const CELL := 12.0            # world units between terrain points
const VIEW := Vector2(704, 1000)
const PAD_W := {2: 120.0, 3: 84.0, 5: 58.0}

var kind := "Hills"
var noise := FastNoiseLite.new()

func world_index() -> int:
	return int((level - 1) / LEVELS_PER_WORLD) % WORLDS.size()

## 0 on the first tour of the worlds, 1 on the second...
func lap() -> int:
	return int((level - 1) / (LEVELS_PER_WORLD * WORLDS.size()))

func world() -> Dictionary:
	return WORLDS[world_index()]

## 1..LEVELS_PER_WORLD inside the current world.
func world_level() -> int:
	return (level - 1) % LEVELS_PER_WORLD + 1

## 0..1 over the whole first tour (then stays 1).
func tour() -> float:
	return clampf(float(level - 1) / float(LEVELS_PER_WORLD * WORLDS.size() - 1), 0.0, 1.0)

## The level's landscape kind (level 1 is always gentle hills).
func level_kind() -> String:
	var k: Array = world().kinds
	return k[(world_level() - 1) % k.size()]

## 0..1: how wild the elevation gets: climbs inside each world and world by world.
func depth() -> float:
	var inside := float(world_level() - 1) / float(LEVELS_PER_WORLD - 1)
	return clampf(inside * 0.45 + world_index() * 0.08 + lap() * 0.3, 0.0, 1.0)

func gravity() -> float:
	var inside := float(world_level() - 1) / float(LEVELS_PER_WORLD - 1)
	return GRAVITY_BASE * float(world().g) * (0.7 + 0.3 * ramp()) * (1.0 + 0.12 * inside) * (1.0 + 0.08 * lap())

func max_fuel() -> float:
	return maxf(150.0, lerpf(330.0, 290.0, tour()) - lap() * 20.0) * float(stats.fuel) * (1.0 + EASY_FUEL * easy())   # the world is bigger: more to fly

## How much the first campaign missions help: 1 on missions 1-3, then less each mission, 0 from mission 9 (the second world).
## Owner 2026-12-30: "for the first few missions, give us more fuel/shields".
const EASY_FUEL := 0.5           # so much more in the tank at 1
const EASY_HULL := 0.5           # so much more hull
func easy() -> float:
	return clampf((9.0 - level) / 6.0, 0.0, 1.0) if mode == "campaign" else 0.0

## Side push right now (+ = to the right): gusts that swell and turn.
func wind_now() -> float:
	var w := float(world().wind) * (1.0 + 0.15 * lap())
	if w <= 0.0:
		return 0.0
	return w * (0.55 * sin(clock * 0.35 + level) + 0.3 * sin(clock * 1.1) + 0.15 * sin(clock * 2.7))

func new_terrain() -> void:
	size = Vector2(VIEW.x * 3.0, VIEW.y * 2.0)
	rng.seed = 90001 + level * 7919 + seed_add
	kind = level_kind()
	noise.seed = rng.randi()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.004
	noise.fractal_octaves = 3
	var n := int(size.x / CELL)
	var floor_y := size.y - 30.0
	var top_y := size.y * 0.3
	var mid := lerpf(size.y * 0.72, size.y * 0.62, depth())
	var amp := lerpf(110.0, 330.0, depth())
	var h: Array = []
	for i in n + 1:
		var x := i * CELL
		h.append(mid + amp * noise.get_noise_1d(x))
	match kind:
		"Canyon":
			var c := rng.randf_range(0.35, 0.65) * n
			var half := rng.randf_range(14, 22)
			var deep := lerpf(220.0, 620.0, depth())
			for i in n + 1:
				var d := absf(i - c) / half
				if d < 1.0:
					h[i] += deep * (1.0 - pow(d, 4.0))      # steep walls, flat floor
		"Mesas":
			var x0 := rng.randi_range(4, 20)
			while x0 < n - 10:
				var w := rng.randi_range(16, 34)
				var lift := rng.randf_range(0.4, 1.0) * lerpf(150.0, 380.0, depth())
				for i in range(x0, mini(n, x0 + w) + 1):
					var e := mini(i - x0, x0 + w - i)
					h[i] -= lift * clampf(e / 3.0, 0.0, 1.0)  # near-vertical cliff edges
				x0 += w + rng.randi_range(10, 26)
		"Spires":
			for k in 5 + int(depth() * 6):
				var c := rng.randi_range(6, n - 6)
				var hgt := rng.randf_range(0.5, 1.0) * lerpf(220.0, 520.0, depth())
				var half := rng.randf_range(3.0, 6.0)
				for i in range(maxi(0, c - 8), mini(n, c + 8) + 1):
					var d := absf(i - c) / half
					if d < 1.0:
						h[i] -= hgt * (1.0 - d * d)
		"Craters":
			for k in 4 + int(depth() * 3):
				var c := rng.randi_range(12, n - 12)
				var r := rng.randf_range(9.0, 18.0)
				var deep := rng.randf_range(0.5, 1.0) * lerpf(130.0, 360.0, depth())
				for i in range(maxi(0, c - int(r * 1.4)), mini(n, c + int(r * 1.4)) + 1):
					var d := absf(i - c) / r
					if d < 1.0:
						h[i] += deep * (1.0 - d * d)        # bowl
					elif d < 1.4:
						h[i] -= deep * 0.35 * (1.4 - d) / 0.4  # raised rim
		"Staircase":
			var steps := 5 + int(depth() * 3)
			var drop := lerpf(70.0, 150.0, depth())
			var dir := 1 if rng.randf() < 0.5 else -1
			for i in n + 1:
				var t := float(i) / n if dir > 0 else 1.0 - float(i) / n
				var s := floorf(t * steps)
				var frac := t * steps - s
				h[i] += (s + smoothstep(0.85, 1.0, frac) - steps / 2.0) * drop
	for i in n + 1:
		h[i] = clampf(h[i], top_y, floor_y)
	var used := _place_pads(h, n)
	_place_zones(h, n, used)
	_flood(h, n)
	terrain = PackedVector2Array()
	for i in n + 1:
		terrain.append(Vector2(i * CELL, h[i]))
	_fill_map()
	_spawn()

## ×5 in the lowest spot, ×2 on the highest, ×3 somewhere in between.
func _place_pads(h: Array, n: int) -> Dictionary:
	pads = []
	var used := {}
	var order := [5, 2, 3]
	for mult in order:
		var cells := int(ceil((PAD_W[mult] + (24.0 if level <= 3 else 0.0)) / CELL))
		var best := -1
		var best_score := INF
		for tries in 160:
			var i0 := rng.randi_range(2, n - cells - 2)
			var clash := false
			for k in range(i0 - 6, i0 + cells + 7):
				if used.has(k):
					clash = true
					break
			if clash:
				continue
			var y: float = h[i0 + int(cells / 2.0)]
			var sc: float = -y if mult == 5 else (y if mult == 2 else rng.randf())
			if sc < best_score:
				best_score = sc
				best = i0
		if best < 0:
			continue
		var y: float = h[best + int(cells / 2.0)]
		for k in range(best, best + cells + 1):
			h[k] = y
			used[k] = true
		pads.append({"x0": best * CELL, "x1": (best + cells) * CELL, "y": y, "mult": mult, "vx": 0.0})
	return used

## Worlds with something that burns in their lowest places: lava (red) and acid (green).
const LIQUID := {3: "lava", 6: "acid"}
const SHELF := 62.0              # how high a pad's rock stands over it
const SHORE := 4                 # so many cells of dry rock on each side of a pad or a person
var lake_y := 0.0                # the height of its surface, 0 = none on this map

func liquid() -> String:
	return LIQUID.get(world_index(), "") if lake_y > 0.0 else ""

## The lowest places of the map lie under lava / acid. Pads and people never do (owner 2026-12-31: "there should
## NOT be any landing where the lava is"): their ground is lifted to a shelf of rock that joins the nearest dry land.
func _flood(h: Array, n: int) -> void:
	lake_y = 0.0
	if not LIQUID.has(world_index()):
		return
	var by_depth := h.duplicate()
	by_depth.sort()
	var decks: Array = pads + zones
	var was: Array = decks.map(func(d): return d.y)
	var least := lerpf(0.10, 0.16, float(world_level() - 1) / float(LEVELS_PER_WORLD - 1))      # so much of it stays open
	var best_y := 0.0
	var best_part := -1.0
	for part in [0.16, 0.22, 0.28, 0.34, 0.40, 0.46]:      # higher until enough is left between the shelves
		for i in decks.size():
			decks[i].y = was[i]
		var g := h.duplicate()
		lake_y = minf(by_depth[int((n + 1) * (1.0 - part))], float(by_depth[n]) - 40.0)
		_shelves(g, n, decks)
		var open := 0
		for y in g:
			open += int(y > lake_y + 6.0)
		if float(open) / n > best_part:
			best_part = float(open) / n
			best_y = lake_y
		if best_part >= least:
			break
	lake_y = best_y
	for i in decks.size():
		decks[i].y = was[i]
	_shelves(h, n, decks)

func _shelves(h: Array, n: int, decks: Array) -> void:
	var top := lake_y - SHELF
	for d in decks:
		var a := int(round(float(d.x0) / CELL))
		var b := int(round(float(d.x1) / CELL))
		if float(d.y) <= top:             # high enough: only its edges must not dip in
			for i in range(maxi(0, a - SHORE), mini(n, b + SHORE) + 1):
				h[i] = minf(h[i], lake_y - 20.0)
			continue
		d.y = top
		# which side is land nearer on?
		var l := a
		while l > 0 and h[l] > top:
			l -= 1
		var r := b
		while r < n and h[r] > top:
			r += 1
		var left: bool = l > 0 and (a - l <= r - b or r >= n)
		var from := maxi(0, l if left else a - SHORE)
		var to := mini(n, b + SHORE if left or r >= n else r)
		for i in range(from, to + 1):
			h[i] = minf(h[i], top)
		for i in range(1, 4):             # and down again, steep but no wall
			for k in [from - i, to + i]:
				if k >= 0 and k <= n:
					h[k] = minf(h[k], top + SHELF * 0.45 * i)
	# another pad's shelf may have grown over one: its deck stays level
	for d in decks:
		for i in range(int(round(float(d.x0) / CELL)), int(round(float(d.x1) / CELL)) + 1):
			h[i] = d.y

## Is there lava / acid at x?
func wet(x: float) -> bool:
	return lake_y > 0.0 and solid_at(x) > lake_y

## What lies under a lander at x: rock, or the surface of lava / acid.
func ground_at(x: float) -> float:
	return minf(solid_at(x), lake_y) if lake_y > 0.0 else solid_at(x)

## Straight index into the evenly spaced points (the base walks the list).
func solid_at(x: float) -> float:
	if terrain.is_empty():
		return size.y
	var i := clampi(int(x / CELL), 0, terrain.size() - 2)
	var a := terrain[i]
	var b := terrain[i + 1]
	return lerpf(a.y, b.y, clampf((x - a.x) / CELL, 0.0, 1.0))

func highest_point() -> float:
	var y := size.y
	for p in terrain:
		y = minf(y, p.y)
	return y

## The highest ground between two x (smallest y).
func top_between(x0: float, x1: float) -> float:
	var y := size.y
	for i in range(clampi(int(x0 / CELL), 0, terrain.size() - 1), clampi(int(x1 / CELL) + 1, 0, terrain.size() - 1) + 1):
		y = minf(y, terrain[i].y)
	return minf(y, lake_y) if lake_y > 0.0 else y

# ---------- modes and missions ----------

const MODES := ["campaign", "expedition", "rescue", "race", "daily"]
const LEVELS := 64
## What each of a world's 8 campaign missions asks (the first world brings the kinds in one by one).
const MISSIONS := [
	["land", "collect", "precision", "rescue", "race", "cargo", "collect", "rescue"],
	["collect", "rescue", "cargo", "race", "precision", "fuel", "rescue", "cargo"],
	["land", "race", "rescue", "collect", "cargo", "fuel", "race", "rescue"],
	["collect", "cargo", "rescue", "race", "fuel", "precision", "cargo", "rescue"],
	["precision", "race", "collect", "rescue", "precision", "cargo", "race", "rescue"],
	["collect", "rescue", "fuel", "race", "cargo", "collect", "precision", "rescue"],
	["rescue", "cargo", "race", "fuel", "collect", "rescue", "race", "cargo"],
	["precision", "collect", "cargo", "race", "rescue", "fuel", "cargo", "rescue"],
]
## Abilities open as the first world goes on (missions done). The shield is there from the start (until 2026-12-30: after 6).
const UNLOCKS := {"shield": 0, "hover": 2, "boost": 4}
const HOLD := {"boost": 0.9, "shield": 6.0, "hover": 3.5}      # seconds each one lasts
const SEATS := 3
const RESCUE_TIME := 100.0
const RESCUE_BONUS := 20.0

var mode := "expedition"
var mission := "land"
var seed_add := 0
var ship := "pioneer"
var stats := Ships.stats("pioneer", {})
var open_abilities: Array = ["hover", "boost", "shield"]
var assist := true               # the nose settles where the stick points, upright when let go

var god := false                 # the testing panel: nothing hurts, the tank stays full
var hull := 100.0
var charges := {"boost": 1, "shield": 1, "hover": 1}
var active := {"boost": 0.0, "shield": 0.0, "hover": 0.0}
var events: Array = []           # [name, ...]
var flight_time := 0.0
var time_left := 0.0             # rescue mode
var damage_taken := 0.0
var soft := false                # the last touchdown was a gentle one
var last_points := 0
var bonus := 0                   # expedition: points picked up on this map

var goal_pad := 0                # index in pads
var zones: Array = []            # {"x0", "x1", "y", "wait", "crate"}: flat spots with someone / something on them
var items: Array = []            # {"kind", "pos", "taken"}: crystal, fuel, repair, battery
var gates: Array = []            # {"pos", "dir", "done"}
var gate_i := 0
var aboard := 0
var cargo := 0
var saved := 0
var need := 0                    # crystals / people / crates / gates of this mission
var got := 0
var docked := {}                 # the pad or zone it stands on ({} in the air)
var dock_t := 0.0
var hurt_t := 0.0                # just hit: nothing else hurts for a moment
var _bump_t := 0.0
var safe_pos := Vector2.ZERO     # where a Continue or a race restart puts it back
var _start := Vector2.ZERO

var meteor_every := 0.0
var bolt_every := 0.0
var vents: Array = []            # {"x", "y", "kind": ice / lava / gas, "phase"}
var whirls: Array = []           # {"x", "v"}
var wells: Array = []            # {"pos"}
var _hit_n := -1                 # number of the meteor / bolt that already hit

## Everything about a flight before its map is made.
func prepare(p_mode: String, p_level: int, p_ship: String = "pioneer", upgrades: Dictionary = {}, extra_seed: int = 0) -> void:
	mode = p_mode
	level = maxi(1, p_level)
	ship = p_ship
	stats = Ships.stats(p_ship, upgrades)
	seed_add = extra_seed
	landers = 3 if mode == "expedition" else 1
	score = 0
	saved = 0
	time_left = RESCUE_TIME
	rng.seed = 5
	new_terrain()

func mission_of(lv: int) -> String:
	var l := (lv - 1) % LEVELS
	return MISSIONS[int(l / LEVELS_PER_WORLD)][l % LEVELS_PER_WORLD]

func ramp() -> float:
	return clampf(float(level - 1) / 11.0, 0.0, 1.0) if mode in ["campaign", "expedition"] else 0.55

func safe_vy() -> float:
	return lerpf(65.0, SAFE_VY, ramp()) * float(stats.legs)

func safe_vx() -> float:
	return lerpf(40.0, SAFE_VX, ramp()) * float(stats.legs)

func safe_tilt() -> float:
	return lerpf(0.4, 0.26, ramp())

func max_hull() -> float:
	return float(stats.hull) * (1.0 + EASY_HULL * easy())

## Charges an ability starts with: the first missions bring more shields (two more on 1-4, one more on 5-8).
func max_charges(which: String = "") -> int:
	return int(stats.charges) + ((2 if level <= 4 else 1) if which == "shield" and easy() > 0.0 else 0)

func _pick_mission() -> void:
	match mode:
		"campaign": mission = mission_of(level)
		"daily": mission = ["collect", "rescue", "cargo", "precision", "race", "fuel"][absi(seed_add) % 6]
		"race": mission = "race"
		"rescue": mission = "rescue"
		_: mission = "land"

## Flat spots between the pads for people and crates.
func _place_zones(h: Array, n: int, used: Dictionary) -> void:
	_pick_mission()
	zones = []
	var count := 0
	if mission == "rescue":
		count = 4 if mode == "rescue" else mini(4, 1 + int((world_level() + 1) / 2.0) + int(world_index() / 4.0))
		if mode == "campaign" and level <= 8:
			count = mini(count, 2 if level < 8 else 3)
	elif mission == "cargo":
		count = 1 if world_index() < 3 else 2
	var cells := 8 if level <= 12 else 7
	for z in count:
		var best := -1
		var best_sc := -INF
		for tries in 90:
			var i0 := rng.randi_range(5, n - cells - 5)
			var clash := false
			for k in range(i0 - 5, i0 + cells + 6):
				if used.has(k):
					clash = true
					break
			if clash:
				continue
			var y: float = h[i0 + int(cells / 2.0)]
			var bumpy := 0.0
			for k in range(i0, i0 + cells + 1):
				bumpy = maxf(bumpy, absf(h[k] - y))
			var far := 9999.0
			for o in zones:
				far = minf(far, absf(o.x0 - i0 * CELL))
			var sc: float = -bumpy + minf(far, 700.0) * 0.12
			if sc > best_sc:
				best_sc = sc
				best = i0
		if best < 0:
			continue
		var gy: float = h[best + int(cells / 2.0)]
		for k in range(best, best + cells + 1):
			h[k] = gy
			used[k] = true
		zones.append({"x0": best * CELL, "x1": (best + cells) * CELL, "y": gy, "wait": 1 if mission == "rescue" else 0,
			"crate": 1 if mission == "cargo" else 0, "vx": 0.0})

func _pad_index(mult: int) -> int:
	for i in pads.size():
		if pads[i].mult == mult:
			return i
	return 0

func _air_spot(low: float, high: float) -> Vector2:
	var p := Vector2(size.x / 2.0, 300.0)
	for tries in 40:
		var x := rng.randf_range(140.0, size.x - 140.0)
		p = Vector2(x, maxf(70.0, top_between(x - 50.0, x + 50.0) - rng.randf_range(low, high)))
		var free := true
		for it in items:
			if it.pos.distance_to(p) < 170.0:
				free = false
		for w in wells:
			if w.pos.distance_to(p) < 190.0:
				free = false
		if free:
			break
	return p

## What stands and hangs on this map: the goal, crystals, cans, gates, and what the world throws.
func _fill_map() -> void:
	items = []
	gates = []
	vents = []
	whirls = []
	wells = []
	meteor_every = 0.0
	bolt_every = 0.0
	gate_i = 0
	got = 0
	need = 0
	aboard = 0
	cargo = 0
	bonus = 0
	flight_time = 0.0
	damage_taken = 0.0
	hull = max_hull()
	for k in charges:
		charges[k] = max_charges(k)
	goal_pad = _pad_index({"precision": 5, "fuel": 5, "cargo": 5, "race": 3, "rescue": 2}.get(mission, 2))
	var h := world_level()
	var w := world_index()
	if lap() > 0:
		h = LEVELS_PER_WORLD
	match w:
		0:
			if h >= 5:
				meteor_every = 5.0
		1:
			_add_whirls(1 + int(h / 3.0))
		2:
			_add_vents("ice", 2 + int(h / 2.0))
		3:
			_add_vents("lava", 2 + int(h / 2.0))
			if h >= 4:
				meteor_every = 5.5
		4:
			_add_whirls(2 + int(h / 3.0))
			if mission in ["precision", "cargo"] or (h >= 5 and mission != "land"):
				_float_goal()
		5:
			for i in 1 + int(h / 3.0):
				_add_well()
		6:
			_add_vents("gas", 3 + int(h / 2.0))
			if h >= 6:
				meteor_every = 6.0
		7:
			bolt_every = 6.4 - 0.2 * h
			if h >= 6:
				_add_well()
	if mode == "race":             # a clean track: only the wind and the wells
		vents = []
		meteor_every = 0.0
		bolt_every = 0.0
	match mission:
		"collect":
			need = mini(8, 3 + int(h / 2.0) + int(w / 3.0))
			for i in need:
				items.append({"kind": "crystal", "pos": _air_spot(70.0, 230.0), "taken": false})
		"rescue", "cargo":
			need = zones.size()
		"race":
			_lay_gates()
			need = gates.size()
		"fuel":
			for i in 4:
				items.append({"kind": "fuel", "pos": _air_spot(80.0, 200.0), "taken": false})
	if mission != "race":
		for k in (["fuel", "battery"] if h < 4 else ["fuel", "battery", "repair"]):
			items.append({"kind": k, "pos": _air_spot(90.0, 260.0), "taken": false})
		if mode == "expedition":
			for i in 3:
				items.append({"kind": "crystal", "pos": _air_spot(70.0, 230.0), "taken": false})

## A gravity well, never over a pad or a person: there must be a way down.
func _add_well() -> void:
	for tries in 30:
		var p := _air_spot(200.0, 330.0)
		var clear := true
		for d in pads + zones:
			if absf((d.x0 + d.x1) / 2.0 - p.x) < 190.0:
				clear = false
		if clear:
			wells.append({"pos": p})
			return

func _add_vents(kind_: String, n: int) -> void:
	for i in n:
		for tries in 40:
			var x := rng.randf_range(90.0, size.x - 90.0)
			var ok := true
			for p in pads + zones:
				if x > p.x0 - 70.0 and x < p.x1 + 70.0:
					ok = false
			for v in vents:
				if absf(v.x - x) < 150.0:
					ok = false
			if ok:
				vents.append({"x": x, "y": ground_at(x), "kind": kind_, "phase": rng.randf() * VENT_CYCLE})
				break

func _add_whirls(n: int) -> void:
	for i in n:
		whirls.append({"x": rng.randf() * size.x, "v": rng.randf_range(16.0, 34.0) * (1.0 if rng.randf() < 0.5 else -1.0)})

## Dune World: the goal is a barge that hangs in the air and glides to and fro.
func _float_goal() -> void:
	var p: Dictionary = pads[goal_pad]
	var wd: float = maxf(96.0, p.x1 - p.x0)
	var cx := clampf((p.x0 + p.x1) / 2.0, 330.0, size.x - 330.0)
	var top := top_between(cx - 260.0, cx + 260.0) - 70.0
	pads[goal_pad] = {"x0": cx - wd / 2.0, "x1": cx + wd / 2.0, "y": top, "mult": p.mult, "vx": 0.0, "air": true, "cx": cx, "w": wd, "amp": 130.0}
	_move_barge()

func _move_barge() -> void:
	for p in pads:
		if p.get("air", false):
			var k := 0.09
			var x: float = p.cx + sin(clock * k * TAU / 2.0) * p.amp
			p.vx = cos(clock * k * TAU / 2.0) * p.amp * k * TAU / 2.0
			p.x0 = x - p.w / 2.0
			p.x1 = x + p.w / 2.0

func _lay_gates() -> void:
	var n := 8 if mode == "race" else mini(9, 5 + int(world_level() / 3.0) + int(world_index() / 4.0))
	var pts: Array = []
	for i in n:
		var x := lerpf(330.0, size.x - 170.0, float(i) / (n - 1))
		var alt := rng.randf_range(80.0, 150.0) if i % 2 == 0 else rng.randf_range(170.0, 320.0)
		pts.append(Vector2(x, maxf(80.0, top_between(x - 60.0, x + 60.0) - alt)))
	if mode == "race":            # there and back
		for i in range(n - 2, -1, -1):
			var x: float = pts[i].x + (110.0 if i > 0 else 0.0)
			var alt := rng.randf_range(90.0, 330.0)
			pts.append(Vector2(x, maxf(80.0, top_between(x - 60.0, x + 60.0) - alt)))
	for i in pts.size():
		var a: Vector2 = pts[maxi(0, i - 1)]
		var b: Vector2 = pts[mini(pts.size() - 1, i + 1)]
		gates.append({"pos": pts[i], "dir": (b - a).normalized(), "done": false})
	wells = wells.filter(_clear_of_gates)

func _clear_of_gates(w: Dictionary) -> bool:
	for g in gates:
		if g.pos.distance_to(w.pos) < 210.0:
			return false
	return true

func _spawn() -> void:
	if safe_pos == Vector2.ZERO or _start == Vector2.ZERO or state != "crashed":
		var x := rng.randf_range(size.x * 0.3, size.x * 0.7)
		if mission == "race":
			x = 140.0
		_start = Vector2(x, maxf(60.0, minf(highest_point() - 260.0, 420.0) if mission != "race" else top_between(x - 80.0, x + 80.0) - 190.0))
		safe_pos = _start
	pos = _start
	var drift := 0.0 if mission == "race" else 30.0 * ramp()
	vel = Vector2(rng.randf_range(-drift, drift), 0.0)
	angle = 0.0
	clock = 0.0
	docked = {}
	dock_t = 0.0
	for k in active:
		active[k] = 0.0
	hull = max_hull()
	fuel = max_fuel() * (0.42 if mission == "fuel" else 1.0)
	_hit_n = -1
	hurt_t = 0.0
	in_lake = false
	state = "flying"

## A Continue: whole again above the last safe place, everything done so far kept.
func revive() -> void:
	if mode == "expedition":
		landers = 3
		_spawn()
		return
	landers = 1
	_back_to_safe()
	if mode == "rescue":
		time_left = maxf(time_left, 40.0)

func _back_to_safe() -> void:
	pos = safe_pos
	vel = Vector2.ZERO
	angle = 0.0
	docked = {}
	hull = max_hull()
	fuel = maxf(fuel, max_fuel() * 0.6)
	hurt_t = 1.5
	active.shield = 2.5
	state = "flying"

# ---------- flying ----------

func step(dt: float, turn: int, thrust: bool) -> String:
	return fly(dt, float(turn), thrust)

## An ability with a charge left starts at once. True when it did.
func use(which: String) -> bool:
	if state != "flying" or not open_abilities.has(which) or int(charges[which]) <= 0 or float(active[which]) > 0.0:
		return false
	if which == "hover" and not docked.is_empty():
		return false
	charges[which] -= 1
	active[which] = HOLD[which]
	events.append(["use", which])
	return true

## One frame. turn = -1..1 (a stick may lean half way).
func fly(dt: float, turn: float, thrust: bool) -> String:
	if state != "flying":
		return ""
	clock += dt
	flight_time += dt
	if god:
		fuel = max_fuel()
	hurt_t = maxf(0.0, hurt_t - dt)
	_bump_t = maxf(0.0, _bump_t - dt)
	for k in active:
		if active[k] > 0.0:
			active[k] = maxf(0.0, active[k] - dt)
			if active[k] <= 0.0:
				events.append(["end", k])
	_move_barge()
	if mode == "rescue":
		time_left -= dt
		if time_left <= 0.0:
			time_left = 0.0
			state = "over"
			events.append(["time"])
			return "crashed"
	if not docked.is_empty():
		return _stand(dt, thrust)
	var burn: bool = active.boost > 0.0 or (thrust and (fuel > 0.0 or mode == "race"))
	var rate := TURN * float(stats.turn)
	if active.hover > 0.0:           # hands off: upright, still, no weight
		angle = move_toward(angle, 0.0, 3.0 * dt)
		vel = vel.move_toward(Vector2.ZERO, 170.0 * dt)
	else:
		if assist:
			angle = move_toward(angle, turn * 1.15, rate * dt)
		else:
			angle = clampf(angle + turn * rate * dt, -PI / 2.0, PI / 2.0)
			if turn == 0.0:
				angle = move_toward(angle, 0.0, stabiliser() * dt)
		vel.y += gravity() * dt
		vel.x += wind_now() * dt
		if burn:
			var push := THRUST * float(stats.thrust) * (0.82 if cargo > 0 else 1.0) * (2.5 if active.boost > 0.0 else 1.0)
			vel += Vector2(sin(angle), -cos(angle)) * push * dt
			if active.boost <= 0.0 and mode != "race":
				fuel = maxf(0.0, fuel - FUEL_BURN * dt)
		_world_push(dt)
		vel = vel.limit_length(280.0)
	pos += vel * dt
	if pos.x < 20.0 or pos.x > size.x - 20.0:
		pos.x = clampf(pos.x, 20.0, size.x - 20.0)
		vel.x = -vel.x * 0.4
	if pos.y < 20.0:
		pos.y = 20.0
		vel.y = maxf(vel.y, 0.0)
	_pick_up()
	_world_harm(dt)
	if lake_y > 0.0 and state == "flying":
		_burn_in(dt)
	if state == "flying":
		_touch(dt)
	if state == "crashed":
		landers -= 1
		return "crashed"
	return "landed" if state == "landed" else ""

## A pad or a flat spot right under both feet.
func _deck_under(x: float) -> Dictionary:
	for p in pads + zones:
		if x - 7.0 >= p.x0 and x + 7.0 <= p.x1:
			return p
	return {}

func _touch(dt: float) -> void:
	var feet := pos.y + LANDER_H
	var deck := _deck_under(pos.x)
	if not deck.is_empty() and vel.y >= 0.0 and feet >= deck.y and feet - vel.y * dt - 6.0 <= deck.y:
		var rel := vel.x - float(deck.vx)
		var k := maxf(maxf(vel.y / safe_vy(), absf(rel) / safe_vx()), absf(angle) / safe_tilt())
		if active.shield > 0.0 or k <= 2.0:
			soft = k <= 1.0 or active.shield > 0.0
			last_points = landing_points_on(deck, vel.y)
			if not soft:
				_hurt(16.0 + 44.0 * (k - 1.0), "hard")
			if hull > 0.0:
				_dock(deck)
				return
	var worst := 0.0
	var at := pos.x
	for o in [Vector2(-12, LANDER_H), Vector2(12, LANDER_H), Vector2(-13, 0), Vector2(13, 0)]:
		var q: Vector2 = pos + o
		var deep: float = q.y - solid_at(q.x)
		if deep > worst:
			worst = deep
			at = q.x
	if worst <= 0.0:
		return
	var slope := (solid_at(at + 7.0) - solid_at(at - 7.0)) / 14.0
	var n := Vector2(slope, -1.0).normalized()
	pos += n * (worst * absf(n.y) + 0.5)
	var vn := vel.dot(n)
	if vn < 0.0:
		var hard := -vn
		vel -= n * vn * (1.9 if active.shield > 0.0 else 1.35)
		vel = vel.lerp(Vector2.ZERO, clampf(dt * 6.0, 0.0, 1.0))
		if _bump_t <= 0.0 and hard > 14.0:
			_bump_t = 0.25
			events.append(["bump", hard, Vector2(at, solid_at(at))])
			if active.shield <= 0.0:
				hurt_t = 0.0
				_hurt((hard - 14.0) * 1.2, "ground")

## In the lava or the acid: it holds the lander up like thick mud, and eats the hull until the engine lifts it out.
const LAKE_BURN := {"lava": 32.0, "acid": 24.0}      # hull a second
const LAKE_SINK := 13.0                               # how deep the feet go in
var in_lake := false
var _lake_t := 0.0
func _burn_in(dt: float) -> void:
	var feet := pos.y + LANDER_H
	var was := in_lake
	in_lake = feet > lake_y and solid_at(pos.x) > lake_y
	if not in_lake:
		_lake_t = 0.0
		return
	var what := liquid()
	if not was:
		events.append(["splash", what, Vector2(pos.x, lake_y)])
	vel.x *= maxf(0.0, 1.0 - 2.6 * dt)
	if vel.y > 0.0:
		vel.y *= maxf(0.0, 1.0 - 9.0 * dt)
	if feet > lake_y + LAKE_SINK:
		pos.y = lake_y + LAKE_SINK - LANDER_H
		vel.y = minf(vel.y, 0.0)
	_lake_t -= dt
	if _lake_t <= 0.0:
		_lake_t = 0.4
		events.append(["burn", what, Vector2(pos.x, lake_y), active.shield > 0.0])
	if active.shield <= 0.0:
		hurt_t = 0.0                     # a knock a moment ago is no protection
		_hurt(float(LAKE_BURN[what]) * dt, what)

const STEADY := ["gas", "lava", "acid"]          # these eat the hull bit by bit, every frame
func _hurt(amount: float, why: String) -> void:
	if hurt_t > 0.0 or amount <= 0.0 or state != "flying" or god:
		return
	if active.shield > 0.0:
		events.append(["blocked", why])
		hurt_t = 0.5
		return
	hull = maxf(0.0, hull - amount)
	damage_taken += amount
	hurt_t = 0.0 if why in STEADY else 0.7
	events.append(["hurt", amount, why])
	if hull <= 0.0:
		state = "crashed"

func _dock(deck: Dictionary) -> void:
	pos.y = deck.y - LANDER_H
	vel = Vector2.ZERO
	angle = 0.0
	dock_t = 0.0
	safe_pos = Vector2(clampf(pos.x, 60.0, size.x - 60.0), deck.y - 150.0)
	if _finishes(deck):
		last_pad = deck
		state = "landed"
		if mode == "expedition":
			score += landing_points()
		return
	docked = deck
	events.append(["dock", soft])

## Does touching down here end the mission?
func _finishes(deck: Dictionary) -> bool:
	if not deck.has("mult") or mode == "rescue":
		return false
	match mission:
		"land": return true
		"collect": return got >= need
		"race": return gate_i >= gates.size() and mode != "race"
		"rescue", "cargo": return false      # people and crates leave first (_stand)
	return deck == pads[goal_pad]

## Standing on a pad or a flat spot: load, unload, fill up; the engine takes it off again.
func _stand(dt: float, thrust: bool) -> String:
	dock_t += dt
	pos.x += float(docked.vx) * dt
	if docked.has("mult"):
		fuel = minf(max_fuel(), fuel + 55.0 * dt)
		if hull < max_hull():
			hull = minf(max_hull(), hull + 14.0 * dt)
		if dock_t >= 0.7 and docked == pads[goal_pad] and mission in ["rescue", "cargo"] and (aboard > 0 or cargo > 0):
			var n := aboard + cargo
			got += n
			saved += aboard
			if mode == "rescue":
				time_left = minf(120.0, time_left + RESCUE_BONUS * n)
			aboard = 0
			cargo = 0
			events.append(["deliver", n])
			if mode == "rescue" and got >= need:
				got = 0
				for z in zones:
					z.wait = 1
				events.append(["wave"])
		if mode != "rescue" and mission in ["rescue", "cargo"] and got >= need:
			last_pad = docked
			state = "landed"
			return "landed"
	else:
		if dock_t >= 0.9 and int(docked.wait) > 0:
			if aboard < SEATS:
				docked.wait = 0
				aboard += 1
				fuel = minf(max_fuel(), fuel + max_fuel() * BOARD_FUEL)
				events.append(["board"])
			elif dock_t < 0.9 + dt * 1.5:
				events.append(["full"])
		if dock_t >= 0.9 and int(docked.crate) > 0 and cargo == 0:
			docked.crate = 0
			cargo = 1
			events.append(["load"])
	if (thrust and dock_t > 0.35 and (fuel > 0.0 or mode == "race")) or active.boost > 0.0:
		vel = Vector2(float(docked.vx), -26.0)
		pos.y -= 3.0
		docked = {}
		events.append(["lift"])
	return ""

func _pick_up() -> void:
	var reach := 30.0 + float(stats.magnet)
	for it in items:
		if it.taken:
			continue
		var d: Vector2 = pos - it.pos
		if d.length() < reach:
			it.taken = true
			events.append(["item", it.kind, it.pos])
			match it.kind:
				"crystal":
					got += 1
					if mode == "expedition":
						bonus += 25
						score += 25
				"fuel": fuel = minf(max_fuel(), fuel + max_fuel() * 0.4)
				"repair": hull = minf(max_hull(), hull + 45.0)
				"battery":
					for k in charges:
						charges[k] = mini(max_charges(k), int(charges[k]) + 1)
	if gate_i < gates.size():
		var g: Dictionary = gates[gate_i]
		if pos.distance_to(g.pos) < GATE_R:
			g.done = true
			gate_i += 1
			got = gate_i
			safe_pos = g.pos
			fuel = minf(max_fuel(), fuel + max_fuel() * GATE_FUEL)
			events.append(["gate", g.pos])
			if mode == "race" and gate_i >= gates.size():
				state = "landed"

const GATE_R := 56.0
const GATE_FUEL := 0.06          # every gate tops the tank up a little
const BOARD_FUEL := 0.3         # so does everyone who climbs in (they bring their can)

# ---------- what the worlds throw ----------

const VENT_CYCLE := 5.0
const VENT_ON := 1.7
const VENT_TALL := 300.0
const METEOR_FALL := 1.7         # seconds from the warning's end to the ground
const WARN := 1.1
const BOLT_WARN := 1.7           # lightning shows its spot this long before it strikes

## 0 = asleep, 0..1 = about to, 1 = blowing.
func vent_power(v: Dictionary) -> float:
	var t := fmod(clock + float(v.phase), VENT_CYCLE)
	if t < VENT_ON:
		return 1.0
	return clampf((t - VENT_CYCLE + WARN) / WARN, 0.0, 0.99) * 0.35

## The meteor on its way: {"n", "from", "to", "k"} (k < 0 = only the warning), or {}.
func meteor() -> Dictionary:
	if meteor_every <= 0.0 or clock < 3.0:
		return {}
	var n := int(clock / meteor_every)
	var t := fmod(clock, meteor_every)
	if t > WARN + METEOR_FALL:
		return {}
	var x := meteor_x(n)
	var to := Vector2(x, ground_at(x))
	return {"n": n, "from": to + Vector2(-420.0 if n % 3 else 420.0, -1100.0), "to": to, "k": (t - WARN) / METEOR_FALL}

## Where meteor n comes down: anywhere on the map, never aimed at the lander (owner 2026-12-30; until then every other
## one came down where it was heading). A pad or a spot with people gets half as many as open ground: every
## second one that would hit it comes down somewhere else.
func meteor_x(n: int) -> float:
	var x := _meteor_roll(n, 0)
	if _on_base(x) and _meteor_dice(n, 9) < 0.5:
		for t in range(1, 9):
			x = _meteor_roll(n, t)
			if not _on_base(x):
				break
	return x

func _meteor_dice(n: int, t: int) -> float:
	return fposmod(sin(float(n) * 78.233 + level * 3.7 + t * 12.9898) * 43758.5453, 1.0)

func _meteor_roll(n: int, t: int) -> float:
	return _meteor_dice(n, t) * (size.x - 300.0) + 150.0

func _on_base(x: float) -> bool:
	for d in pads + zones:
		if x > d.x0 - METEOR_R and x < d.x1 + METEOR_R:
			return true
	return false

const METEOR_R := 34.0           # a lander this close to it is hit
var _aim_n := -1                 # lightning
var _aim_x := 0.0

## The next lightning: {"n", "x", "k"} (k 0..1 = the warning, 1.. = the strike), or {}.
func bolt() -> Dictionary:
	if bolt_every <= 0.0 or clock < 3.0:
		return {}
	var n := int(clock / bolt_every)
	var t := fmod(clock, bolt_every)
	if t > BOLT_WARN + 0.35:
		return {}
	if n + 5000 != _aim_n:           # where you are now; two of three miss on their own, the third wants a move
		_aim_n = n + 5000
		_aim_x = pos.x + [0.0, 95.0, -130.0][n % 3]
	return {"n": n + 5000, "x": clampf(_aim_x, 60.0, size.x - 60.0), "k": t / BOLT_WARN}

func _world_push(dt: float) -> void:
	for v in vents:
		if v.kind == "ice" and vent_power(v) >= 1.0 and absf(pos.x - v.x) < 34.0 and pos.y < v.y and pos.y > v.y - VENT_TALL:
			vel.y -= 150.0 * dt * (1.0 - (v.y - pos.y) / VENT_TALL * 0.6)
	for w in whirls:
		var x := whirl_x(w)
		var gy := ground_at(x)
		if absf(pos.x - x) < 46.0 and pos.y > gy - 230.0:
			vel.x += signf(float(w.v)) * 95.0 * dt
			vel.y -= 34.0 * dt
			angle = clampf(angle + sin(clock * 9.0) * 1.8 * dt, -PI / 2.0, PI / 2.0)
	for w in wells:
		var d: Vector2 = w.pos - pos
		var r := d.length()
		if r < WELL_R and r > 1.0:
			vel += d / r * 62.0 * (1.0 - r / WELL_R) * dt * 1.6

const WELL_R := 260.0

func whirl_x(w: Dictionary) -> float:
	return fposmod(float(w.x) + clock * float(w.v), size.x)

func _world_harm(dt: float) -> void:
	for v in vents:
		if v.kind != "ice" and vent_power(v) >= 1.0 and absf(pos.x - v.x) < 27.0 and pos.y < v.y and pos.y > v.y - VENT_TALL * (0.8 if v.kind == "lava" else 0.6):
			_hurt((26.0 if v.kind == "lava" else 15.0) * (1.0 if v.kind == "lava" else dt), "jet" if v.kind == "lava" else str(v.kind))
	for w in wells:
		if pos.distance_to(w.pos) < 30.0:
			_hurt(30.0, "well")
			vel += (pos - w.pos).normalized() * 120.0
	var m := meteor()
	if not m.is_empty() and m.k > 0.0 and m.n != _hit_n:
		var p: Vector2 = m.from.lerp(m.to, minf(1.0, m.k))
		if pos.distance_to(p) < METEOR_R:
			_hit_n = m.n
			vel += Vector2(m.to - m.from).normalized() * 60.0
			_hurt(38.0, "meteor")
	var b := bolt()
	if not b.is_empty() and b.k >= 1.0 and b.n != _hit_n:
		if absf(pos.x - b.x) < 27.0:
			_hit_n = b.n
			_hurt(30.0, "bolt")

# ---------- what the screen asks ----------

## Where to go now: {"pos", "kind"} (crystal, person, crate, gate, pad).
func goal() -> Dictionary:
	if gate_i < gates.size():
		return {"pos": gates[gate_i].pos, "kind": "gate"}
	if mission == "collect" and got < need:
		var best := {}
		var near := INF
		for it in items:
			if not it.taken and it.kind == "crystal" and pos.distance_to(it.pos) < near:
				near = pos.distance_to(it.pos)
				best = {"pos": it.pos, "kind": "crystal"}
		return best
	if mission in ["rescue", "cargo"]:
		var full := aboard >= SEATS or cargo > 0
		if not full:
			var best := {}
			var near := INF
			for z in zones:
				var c := Vector2((z.x0 + z.x1) / 2.0, z.y)
				if (z.wait > 0 or z.crate > 0) and pos.distance_to(c) < near:
					near = pos.distance_to(c)
					best = {"pos": c, "kind": "person" if z.wait > 0 else "crate"}
			if not best.is_empty():
				return best
	if mission in ["land", "collect", "race"]:
		var best := {}
		var near := INF
		for p in pads:
			var c := Vector2((p.x0 + p.x1) / 2.0, p.y)
			if pos.distance_to(c) < near:
				near = pos.distance_to(c)
				best = {"pos": c, "kind": "pad"}
		return best
	var g: Dictionary = pads[goal_pad]
	return {"pos": Vector2((g.x0 + g.x1) / 2.0, g.y), "kind": "pad"}

## Where it would come down with the engine off: points along the way.
func path_ahead(n: int = 16, dt: float = 0.16) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := pos
	var v := vel
	for i in n:
		v += Vector2(wind_now(), gravity()) * dt
		p += v * dt
		if p.y + LANDER_H >= ground_at(p.x) or p.x < 0.0 or p.x > size.x:
			break
		out.append(p)
	return out

## The x where it meets the ground with the engine off (ten seconds ahead at most).
func falls_to() -> float:
	var p := pos
	var v := vel
	for i in 50:
		v = (v + Vector2(wind_now(), gravity()) * 0.2).limit_length(280.0)
		p += v * 0.2
		p.x = clampf(p.x, 20.0, size.x - 20.0)
		if p.y + LANDER_H >= ground_at(p.x):
			break
	return p.x

func landing_points_on(deck: Dictionary, vy: float) -> int:
	return int(50 * int(deck.get("mult", 1)) + fuel * 0.6 + clampf(1.0 - vy / safe_vy(), 0.0, 1.0) * 50.0)

func landing_points() -> int:
	return last_points

## A crash that did not end the run: again from the start (expedition, campaign retry) or from the last gate (race).
func next() -> void:
	if state == "landed" and mode == "expedition":
		level += 1
		new_terrain()
	elif state == "crashed":
		if mode == "race":
			landers = 1
			flight_time += 3.0
			_back_to_safe()
		elif landers <= 0:
			state = "over"
		else:
			var keep := flight_time
			_spawn()
			flight_time = keep

## Seconds that earn the third star / a race's gold: what the test pilot needs, with some air (tools/test_moon_lander.gd).
func par() -> float:
	if mode == "race":
		return float(RACE_PAR[world_index()])
	if mode == "daily":
		return 0.0
	return float(PARS[(level - 1) % LEVELS])

func stars() -> int:
	return 1 + int(damage_taken <= 0.0) + int(flight_time <= par())

const RACE_PAR := [170, 175, 185, 185, 145, 130, 140, 100]
const PARS := [
	30, 100, 30, 95, 130, 60, 160, 165,
	55, 70, 50, 105, 35, 30, 165, 50,
	30, 95, 155, 70, 55, 50, 110, 270,
	90, 105, 135, 50, 50, 35, 110, 160,
	40, 95, 60, 140, 30, 130, 145, 135,
	60, 100, 65, 165, 155, 115, 30, 150,
	90, 90, 80, 40, 125, 110, 125, 170,
	30, 220, 105, 115, 125, 40, 115, 150]

# ---------- a flight kept on disk ----------

const NOT_KEPT := ["noise", "rng", "stats", "open_abilities", "assist", "events", "ship", "god"]

## Everything about this moment, as text (Resume goes on exactly here).
func snapshot() -> String:
	var d := {}
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not NOT_KEPT.has(p.name) and not (get(p.name) is Object):
			d[p.name] = get(p.name)
	return var_to_str(d)

func restore(text: String) -> void:
	var d = str_to_var(text)
	if not d is Dictionary:
		return
	for k in d:
		if k in self and not NOT_KEPT.has(k) and typeof(d[k]) == typeof(get(k)):
			set(k, d[k])
	if not d.has("lake_y"):          # a flight from before 2026-12-31: its map has no lava to burn in
		lake_y = 0.0
	# the deck it stands on is one of the pads or spots, not a copy
	if not docked.is_empty():
		var x: float = docked.x0
		docked = {}
		for q in pads + zones:
			if is_equal_approx(q.x0, x):
				docked = q
	hull = minf(hull, max_hull())
	fuel = minf(fuel, max_fuel())

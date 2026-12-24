extends RefCounted

## Sky Hop RELOADED: climb a 3D stone tower in the sky (owner 2026-12-08: "like the
## preview image, climbing a 3D tower; traps, trap doors, power-ups; each level a
## bigger, harder tower"). Pure simulation in metres, no nodes (sky_hop_world.gd draws it).
##
## The hopper runs around the tower on a circle of radius R_PATH: x is the distance
## along that circle (wraps at CIRC), y the height. It bounces by itself on every
## platform it lands on; steering moves it round the tower.
##
## Platforms: "plain" grass, "crumble" (breaks when landed on), "move" (slides round),
## "spring" (red mushroom: launches high), "trap" (trapdoor: opens and shuts on a
## timer; open = you drop through), "spikes" (spikes pop up on a timer; landing on
## them costs a heart), "goal" (the golden top: level cleared).
## Pick-ups float above platforms: "coin" (gold ring, +10), "rocket" (flies you up),
## "shield" (the next hit or fall does nothing), "feather" (higher jumps for a while),
## "magnet" (pulls rings in), "heart" (+1 heart).
## More (owner 2026-12-09: "many more levels, more variety: colours, traps"): 100
## levels in 10 worlds of 10 (THEMES: tower/sky colours and which extra traps show up),
## "cloud" (a puff that fades away and back on a timer), "ice" (slippery: you slide on
## after landing), spinning saw blades that circle the tower (foes; touching one costs a
## heart) and, in the storm world, wind that pushes you round the tower.
## Hearts: 3. A fall (well below the last platform landed on) or spikes cost one; a fall
## puts you back on that platform. No hearts left = over.

const R_TOWER := 3.0
const R_PATH := 4.1
const CIRC := TAU * R_PATH
const GRAVITY := 24.0
const JUMP := 11.6          # ~2.8 m high
const SPRING := 17.5        # ~6.4 m high
const STEER := 7.5          # m/s round the tower
const HOPPER_W := 0.7
const FALL_LIMIT := 9.0     # this far under the last landing = a fall
const PLAT_W := {"cloud": 2.6, "ice": 2.6, "plain": 2.6, "crumble": 2.3, "move": 2.2, "spring": 2.2, "trap": 2.6, "spikes": 2.8, "goal": 5.0}
const TRAP_CYCLE := 3.0     # trapdoor: shut, then open for TRAP_OPEN of every cycle
const TRAP_OPEN := 1.1
const SPIKE_CYCLE := 2.6    # spikes: up for SPIKE_UP of every cycle
const SPIKE_UP := 1.2
const FEATHER_T := 9.0
const MAGNET_T := 10.0
const ROCKET_T := 1.3
const ROCKET_V := 15.0
const HURT_T := 1.2         # blink, no more hurt
const CLOUD_CYCLE := 4.0    # cloud: solid, then gone for CLOUD_GONE of every cycle
const CLOUD_GONE := 1.4
const ICE_SLIDE := 4.5      # m/s slide after landing on ice
const SAW_R := 0.75
const LEVELS := 100         # numbered levels (10 worlds of 10); past 100 the last world repeats
## The worlds (10 levels each): name, colours for sky_hop_world.gd, and the extra traps
## that appear there (on top of the classic ones, which keep growing with the level).
const THEMES := [
	{"name": "Meadow Spire", "stone": ["5c564f", "c9bfae"], "band": "a89a82", "top": "4fae2e", "sky": ["3d8ee8", "bfe4ff"], "fog": "cfe8ff", "sun": "fff1d6", "rock": "7a6650", "leaf": "3f9a3a", "extra": []},
	{"name": "Desert Obelisk", "stone": ["8a5a32", "f0c890"], "band": "d9a05a", "top": "e8c25a", "sky": ["e88a3d", "ffe0a8"], "fog": "ffe3b8", "sun": "ffd9a0", "rock": "a8743e", "leaf": "8aa83a", "extra": ["saw"]},
	{"name": "Frost Pillar", "stone": ["5a7a9a", "e8f4ff"], "band": "a8d8ff", "top": "e8f8ff", "sky": ["7ab8e8", "f0f8ff"], "fog": "e8f4ff", "sun": "e8f0ff", "rock": "6a7a8a", "leaf": "2a6a5a", "extra": ["ice"]},
	{"name": "Cloud Castle", "stone": ["9a8ab8", "f4eeff"], "band": "ffd0f0", "top": "ffb8e8", "sky": ["b87ae8", "ffe0f4"], "fog": "f4e0ff", "sun": "fff0ff", "rock": "a08ab8", "leaf": "e88ad8", "extra": ["cloud"]},
	{"name": "Jungle Temple", "stone": ["3a4a2a", "9aa87a"], "band": "6a8a3a", "top": "2ea84a", "sky": ["2e8a6a", "c8f0c0"], "fog": "c0e8c0", "sun": "f0ffd0", "rock": "5a4a2a", "leaf": "1a7a2a", "extra": ["saw", "cloud"]},
	{"name": "Volcano Stack", "stone": ["2a1a1a", "8a4a3a"], "band": "ff5a1e", "top": "ff7a2e", "sky": ["4a1a1a", "ff8a4a"], "fog": "a84a2a", "sun": "ffb080", "rock": "3a2420", "leaf": "5a3a1a", "extra": ["saw", "ice"]},
	{"name": "Candy Tower", "stone": ["c86a9a", "fff0f8"], "band": "ff8ac8", "top": "8affd8", "sky": ["ff9ad8", "fff0c8"], "fog": "ffe8f4", "sun": "fff8f0", "rock": "e8a0c8", "leaf": "ff6ab8", "extra": ["cloud", "ice"]},
	{"name": "Storm Needle", "stone": ["2a2e3a", "7a8098"], "band": "ffe04a", "top": "6a8aa8", "sky": ["1a2030", "6a7a98"], "fog": "4a5468", "sun": "c8d4ff", "rock": "3a3e48", "leaf": "2a4a3a", "extra": ["saw", "wind"]},
	{"name": "Crystal Spire", "stone": ["2a1a5a", "a88aff"], "band": "4ff7e0", "top": "c8a8ff", "sky": ["1a0a4a", "8a6ae8"], "fog": "4a3a8a", "sun": "e0d0ff", "rock": "3a2a6a", "leaf": "4ff7e0", "extra": ["saw", "cloud", "ice"]},
	{"name": "Golden Summit", "stone": ["6a4a1a", "ffe07a"], "band": "ffcf3a", "top": "fff0a0", "sky": ["e8a83d", "fff4d0"], "fog": "fff0c8", "sun": "fff4d0", "rock": "8a6a2a", "leaf": "c8a83a", "extra": ["saw", "cloud", "ice", "wind"]},
]
const POWER_KINDS := ["rocket", "shield", "feather", "magnet", "heart"]

var level := 1
var height := 0.0           # the goal platform's height
var px := 0.0
var py := 0.0
var vy := 0.0
var face := 1.0
var platforms: Array = []   # {x, y, kind, w, dx, gone, phase, t (since crumble/landed)}
var items: Array = []       # {x, y, kind, taken}
var hearts := 3
var coins := 0
var best := 0.0
var shield := false
var feather := 0.0
var magnet := 0.0
var rocket := 0.0
var hurt := 0.0
var time := 0.0
var foes: Array = []        # saw blades: {x, y, dx, amp, phase, y0}
var slide := 0.0            # ice slide speed (m/s round the tower)
var wind := 0.0             # storm push (m/s), changes direction now and then
var last_land := 0          # platform index to respawn on
var over := false
var won := false
var rng := RandomNumberGenerator.new()

## The tower grows level by level, then keeps growing more slowly.
## (Grows slower past level 10, and stops at level 60, so towers stay light on phones.)
static func tower_height(lv: int) -> float:
	return 36.0 + 14.0 * mini(lv, 10) + 5.0 * clampi(lv - 10, 0, 50)

## This level's world (THEMES entry); 1-10 the first, 91-100 the last, then the last again.
static func theme_of(lv: int) -> Dictionary:
	return THEMES[clampi((lv - 1) / 10, 0, THEMES.size() - 1)]

static func theme_index(lv: int) -> int:
	return clampi((lv - 1) / 10, 0, THEMES.size() - 1)

func has_extra(k: String) -> bool:
	return k in theme_of(level).extra

func reset(lv: int, seed_: int = -1) -> void:
	level = maxi(1, lv)
	rng.seed = seed_ if seed_ >= 0 else (level * 7919 + 13)   # same tower every time for a level
	height = tower_height(level)
	platforms = []
	items = []
	foes = []
	slide = 0.0
	wind = 0.0
	hearts = 3
	coins = 0
	best = 0.0
	shield = false
	feather = 0.0
	magnet = 0.0
	rocket = 0.0
	hurt = 0.0
	time = 0.0
	over = false
	won = false
	face = 1.0
	_generate()
	px = platforms[0].x
	py = platforms[0].y
	vy = JUMP
	last_land = 0

func score() -> int:
	return coins * 10 + int(best) * 5 + (500 * level if won else 0)

func progress() -> float:
	return clampf(best / height, 0.0, 1.0)

## Difficulty 0..1 for this level: quick at first, full at level 40 (was 12 before the
## 100-level update). Each new world also starts a touch easier than the last world's end.
func _hard() -> float:
	var base := clampf((level - 1) / 39.0, 0.0, 1.0)
	var in_world := ((level - 1) % 10) / 9.0
	return clampf(base * 0.85 + 0.15 * in_world * base, 0.0, 1.0)

func _generate() -> void:
	var hard := _hard()
	_add(0.0, 0.0, "plain")
	var x := 0.0
	var y := 0.0
	var power_every := 9 - int(hard * 3)   # a power-up every few platforms
	var n := 0
	while y < height - 3.5:
		var gmin := lerpf(1.3, 1.8, hard)
		var gmax := lerpf(2.0, 2.55, hard)
		y += rng.randf_range(gmin, gmax)
		# Sideways step round the tower: further apart higher up and on harder levels.
		var step := rng.randf_range(lerpf(1.5, 2.5, hard), lerpf(3.4, 5.2, hard))
		x = fposmod(x + step * (1.0 if rng.randf() < 0.62 else -1.0), CIRC)
		var kind := _pick_kind(hard, y)
		_add(x, y, kind)
		n += 1
		# Never leave the only way up as a risky one: a safe stone close by.
		if kind in ["crumble", "trap", "spikes", "cloud"] or (kind == "move" and hard > 0.5):
			var sx := fposmod(x + rng.randf_range(2.6, 3.6) * (1.0 if rng.randf() < 0.5 else -1.0), CIRC)
			var sy := y + rng.randf_range(0.2, 0.7)
			_add(sx, sy, "plain")
		# Rings: a little arc above most platforms.
		if rng.randf() < 0.55:
			for i in 3:
				items.append({"x": fposmod(x + (i - 1) * 0.9, CIRC), "y": y + 1.6 + (0.35 if i == 1 else 0.0), "kind": "coin", "taken": false})
		# Saw blades circling the tower in their worlds, more on later levels.
		if has_extra("saw") and y > 8.0 and rng.randf() < 0.08 + 0.1 * hard:
			var fy := y + rng.randf_range(1.0, 1.6)
			foes.append({"x": fposmod(x + rng.randf_range(-3.0, 3.0), CIRC), "y": fy, "y0": fy,
				"dx": rng.randf_range(1.6, 2.8 + 2.0 * hard) * (1.0 if rng.randf() < 0.5 else -1.0),
				"amp": rng.randf_range(0.0, 0.6), "phase": rng.randf() * TAU})
		if n % power_every == 0:
			var pk: String = POWER_KINDS[rng.randi() % POWER_KINDS.size()]
			items.append({"x": x, "y": y + 1.2, "kind": pk, "taken": false})
	_add(fposmod(x + 2.5, CIRC), height, "goal")

func _pick_kind(hard: float, y: float) -> String:
	if y < 4.0:
		return "plain"
	var r := rng.randf()
	var acc := 0.0
	# Odds grow with the level (owner: harder and harder towers).
	for k in [["spring", 0.07], ["crumble", 0.06 + 0.12 * hard], ["move", (0.04 if level >= 2 else 0.0) + 0.12 * hard],
			["trap", (0.08 if level >= 2 else 0.0) + 0.1 * hard], ["spikes", (0.07 if level >= 3 else 0.0) + 0.1 * hard],
			["cloud", 0.12 + 0.08 * hard if has_extra("cloud") else 0.0], ["ice", 0.14 + 0.08 * hard if has_extra("ice") else 0.0]]:
		acc += float(k[1])
		if r < acc:
			return str(k[0])
	return "plain"

func _add(x: float, y: float, kind: String) -> void:
	platforms.append({"x": x, "y": y, "kind": kind, "w": float(PLAT_W[kind]),
		"dx": (rng.randf_range(1.2, 2.2) + _hard() * 1.5) * (1.0 if rng.randf() < 0.5 else -1.0) if kind == "move" else 0.0,
		"x0": x, "gone": false, "phase": rng.randf() * 3.0, "t": -1.0})

## Trapdoor open right now?
func trap_open(p: Dictionary) -> bool:
	return fposmod(time + p.phase, TRAP_CYCLE) > TRAP_CYCLE - TRAP_OPEN

## Trapdoor open amount 0..1 (for drawing).
func trap_amount(p: Dictionary) -> float:
	var t := fposmod(time + p.phase, TRAP_CYCLE) - (TRAP_CYCLE - TRAP_OPEN)
	if t < 0.0:
		return 0.0
	return clampf(minf(t, TRAP_OPEN - t) / 0.15, 0.0, 1.0)

## Cloud there right now? Fades for drawing via cloud_amount (1 = solid).
func cloud_solid(p: Dictionary) -> bool:
	return fposmod(time + p.phase, CLOUD_CYCLE) < CLOUD_CYCLE - CLOUD_GONE

func cloud_amount(p: Dictionary) -> float:
	var t := fposmod(time + p.phase, CLOUD_CYCLE)
	var g0 := CLOUD_CYCLE - CLOUD_GONE
	if t < g0:   # solid; fades over its last 0.6 s as a warning
		return clampf((g0 - t) / 0.6, 0.3, 1.0)
	return 0.0

func spikes_up(p: Dictionary) -> bool:
	return fposmod(time + p.phase, SPIKE_CYCLE) < SPIKE_UP

func spike_amount(p: Dictionary) -> float:
	var t := fposmod(time + p.phase, SPIKE_CYCLE)
	if t > SPIKE_UP:
		return 0.0
	return clampf(minf(t, SPIKE_UP - t) / 0.12, 0.0, 1.0)

## Shortest signed distance round the circle from a to b.
static func wrap_d(a: float, b: float) -> float:
	return wrapf(b - a, -CIRC / 2.0, CIRC / 2.0)

## One frame; steer -1 / 0 / 1. Returns events: "bounce", "spring", "crumble",
## "coin", "power:<kind>", "hurt", "fall", "shield", "win", "over".
func step(dt: float, steer: float) -> Array:
	var ev: Array = []
	if over or won:
		return ev
	time += dt
	feather = maxf(0.0, feather - dt)
	magnet = maxf(0.0, magnet - dt)
	hurt = maxf(0.0, hurt - dt)
	if steer != 0.0:
		face = signf(steer)
	# Ice: slide on, slowing down. Storm: wind pushes, turning now and then.
	slide = move_toward(slide, 0.0, dt * 1.6)
	if has_extra("wind"):
		wind = sin(time * 0.35 + level) * (1.2 + 1.6 * _hard())
	px = fposmod(px + (steer * STEER + slide + wind) * dt, CIRC)
	for f in foes:
		f.x = fposmod(f.x + f.dx * dt, CIRC)
		f.y = f.y0 + sin(time * 2.0 + f.phase) * f.amp
	for p in platforms:
		if p.kind == "move":
			p.x = fposmod(p.x + p.dx * dt, CIRC)
			if absf(wrap_d(p.x0, p.x)) > 2.2:
				p.dx = -p.dx
		if p.kind == "crumble" and p.t >= 0.0:
			p.t += dt
			if p.t > 0.25:
				p.gone = true
	var old_y := py
	if rocket > 0.0:
		rocket -= dt
		vy = ROCKET_V
	else:
		vy -= GRAVITY * dt
	py += vy * dt
	if vy < 0.0:
		for i in platforms.size():
			var p: Dictionary = platforms[i]
			if p.gone or not (old_y >= p.y and py <= p.y) or not _over(p):
				continue
			if p.kind == "trap" and trap_open(p):
				continue
			if p.kind == "cloud" and not cloud_solid(p):
				continue
			if p.kind == "crumble":
				if p.t < 0.0:
					p.t = 0.0
					ev.append("crumble")
				else:
					continue
			py = p.y
			var j := (JUMP * (1.18 if feather > 0.0 else 1.0))
			vy = SPRING if p.kind == "spring" else j
			if p.kind == "goal":
				won = true
				best = height
				ev.append("win")
				return ev
			if p.kind == "spikes" and spikes_up(p):
				vy = j * 0.8
				_hurt(ev)
			else:
				ev.append("spring" if p.kind == "spring" else "bounce")
			if p.kind == "ice":
				slide = ICE_SLIDE * (face if steer == 0.0 else signf(steer))
			else:
				slide = 0.0
			if p.kind in ["plain", "spring", "spikes", "move", "ice"]:
				last_land = i
			break
	best = maxf(best, minf(py, height))
	# Saw blades.
	for f in foes:
		if Vector2(wrap_d(px, f.x), f.y - (py + 0.6)).length() < SAW_R + 0.45:
			_hurt(ev)
			if over:
				return ev
	# Pick-ups.
	for it in items:
		if it.taken:
			continue
		var dx := wrap_d(px, it.x)
		var d := Vector2(dx, it.y - (py + 0.6))
		if it.kind == "coin" and magnet > 0.0 and d.length() < 6.0:
			it.x = fposmod(it.x - dx * minf(1.0, dt * 6.0), CIRC)
			it.y = lerpf(it.y, py + 0.6, minf(1.0, dt * 6.0))
		if d.length() < 0.85:
			it.taken = true
			match it.kind:
				"coin":
					coins += 1
					ev.append("coin")
				"rocket":
					rocket = ROCKET_T
				"shield":
					shield = true
				"feather":
					feather = FEATHER_T
				"magnet":
					magnet = MAGNET_T
				"heart":
					hearts = mini(hearts + 1, 5)
			if it.kind != "coin":
				ev.append("power:" + it.kind)
	# Fell?
	var floor_y: float = platforms[last_land].y if not platforms[last_land].gone else 0.0
	if py < floor_y - FALL_LIMIT:
		if shield:
			shield = false
			vy = SPRING
			py = floor_y - FALL_LIMIT
			ev.append("shield")
		else:
			hearts -= 1
			ev.append("fall")
			if hearts <= 0:
				over = true
				ev.append("over")
			else:
				var p: Dictionary = platforms[last_land]
				px = p.x
				py = p.y + 0.05
				vy = JUMP
				hurt = HURT_T
	return ev

func _hurt(ev: Array) -> void:
	if hurt > 0.0:
		return
	if shield:
		shield = false
		ev.append("shield")
		return
	hearts -= 1
	hurt = HURT_T
	ev.append("hurt")
	if hearts <= 0:
		over = true
		ev.append("over")

func _over(p: Dictionary) -> bool:
	return absf(wrap_d(p.x, px)) < (p.w + HOPPER_W) / 2.0

## The Continue help: three hearts, back on the last solid stone.
func revive() -> void:
	over = false
	hearts = 3
	slide = 0.0
	var p: Dictionary = platforms[last_land]
	px = p.x
	py = p.y + 0.05
	vy = JUMP
	hurt = HURT_T

## Rocket boost from outside (🚀 help).
func boost() -> void:
	rocket = ROCKET_T

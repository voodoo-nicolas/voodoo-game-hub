extends RefCounted

## Sky Archers: real-time stickman archery on floating islands. No turns: archers on
## the other islands reload and shoot at you while you pull back, aim and fire.
## Pure logic (no Nodes), headless-testable. World is 1280 x 720 units, y points down.

## Balance pass 2026-12-22 (owner: "the first level is hard, on normal", "more spacing between player and
## enemy", "slow down fire rate of the enemies...25%?", "so fast paced that you dont even really have time to
## read", "no levels, or level select", "theres no long term power up"): the battlefield is 1700 wide (was 1280,
## enemies 550-940 away, now 990-1400), enemies fire 25% slower, fewer at once, every wave ends in a stop where
## time waits (supply), armour takes the first hits and falls off, and there is a campaign (LEVELS) with
## lasting gear (sky_archers_progress.gd).
const W := 1700.0                    # was 1280
const H := 720.0
const G := 1100.0                    # gravity, units/s^2
const PLAYER_FEET := Vector2(190.0, 560.0)
# was [Vector2(780, 560), Vector2(1010, 430), Vector2(1170, 300), Vector2(900, 270), Vector2(1160, 590)]
const SLOTS := [Vector2(1180, 560), Vector2(1400, 430), Vector2(1585, 300), Vector2(1270, 280), Vector2(1580, 590)]
const MAX_HP := 100.0
const SHOT_COST := 34.0              # arm power per shot
const ARM_REGEN := 42.0              # arm power per second
const PULL_MAX := 170.0              # longest pull, world units
const PULL_MIN := 26.0
const KINDS := ["normal", "fire", "ice", "blast"]
const UNLOCK_KILLS := [0, 5, 12, 22]  # kills in this run that open each arrow
const COIN_KILL := 100
const COIN_HEAD := 50
const PRICES := {"shield": 300, "triple": 250, "repair": 200}   # "helmet" became "repair": armour is worn from the start
const ERR_DEG := [1.6, 1.0, 0.6]     # enemy aim error multiplier by difficulty (Easy, Normal, Hard)
const RELOAD_MUL := [1.35, 1.0, 0.8]
const FIRE_RATE := 0.75              # enemies fire 25% slower than before (owner 2026-12-22)
const COIN_MUL := [1.0, 1.0, 1.5]    # Hard pays more
const AIM_ERR := [7.6, 3.6]           # degrees off, first fight -> last
const HEAD_R := 17.0
## A clear goal (owner 2026-12-11: "its unclear what you have to do... just kill them nonstop
## til u die?"): the run is WIN_WAVE waves of WAVE_SIZE archers. Clearing a wave sends the
## rest of that wave's archers home, gives a short breather, coins and some health back.
## Clearing wave WIN_WAVE wins the run; the player may then keep going, endless, for a record.
const WAVE_SIZE := 5
const WIN_WAVE := 10
const WAVE_BREAK := 1.8              # the "wave cleared" banner, then time stops (supply) until next_wave(). Was 3.5, no stop
const WAVE_BONUS := 40               # coins per cleared wave, times the wave number
const WAVE_HEAL := 20.0              # health back after each cleared wave

## Armour (owner 2026-12-22: "as they get shot with arrows, the armor can fall off, or break"): a worn piece
## takes the whole hit; after armor level + 1 hits it breaks off and that part is bare.
const PIECES := ["helmet", "chest", "greaves"]
const PIECE_OF := {"head": "helmet", "body": "chest", "legs": "greaves"}
const PART_DMG := {"head": 28.0, "body": 14.0, "legs": 10.0}
const GEAR := ["armor", "bow", "arm", "heart"]   # lasting upgrades, level 0..GEAR_MAX each
const GEAR_MAX := 5
## Enemy archers. armour = hits their helmet / plate takes first; head = damage of a clean headshot.
const TYPES := {
	"s": {"name": "scout", "hp": 0, "helmet": 0, "plate": 0, "head": 990, "scale": 1.0, "arrows": 1, "coin": 1.0},
	"g": {"name": "guard", "hp": 0, "helmet": 1, "plate": 0, "head": 990, "scale": 1.0, "arrows": 1, "coin": 1.3},
	"h": {"name": "heavy", "hp": 10, "helmet": 1, "plate": 2, "head": 990, "scale": 1.08, "arrows": 1, "coin": 1.6},
	"c": {"name": "captain", "hp": 90, "helmet": 2, "plate": 2, "head": 50, "scale": 1.3, "arrows": 2, "coin": 5.0},
}
## The campaign. waves: archers in order (TYPES keys); at_once: how many stand on the islands together;
## move: how far their islands drift up and down. Five levels to a region, a captain closes each region.
const LEVELS := [
	{"waves": ["sss"], "at_once": 1, "move": 0.0},
	{"waves": ["ss", "sss"], "at_once": 1, "move": 0.0},
	{"waves": ["sss", "sg"], "at_once": 2, "move": 0.0},
	{"waves": ["sgs", "ssg"], "at_once": 2, "move": 0.0},
	{"waves": ["sss", "c"], "at_once": 2, "move": 0.0},
	{"waves": ["sss", "sgs"], "at_once": 2, "move": 26.0},
	{"waves": ["sgs", "ggs"], "at_once": 2, "move": 26.0},
	{"waves": ["sss", "ggs"], "at_once": 3, "move": 0.0},
	{"waves": ["sgg", "sgsg"], "at_once": 2, "move": 40.0},
	{"waves": ["gsg", "cs"], "at_once": 2, "move": 0.0},
	{"waves": ["ssh", "shs"], "at_once": 2, "move": 0.0},
	{"waves": ["sss", "hgs"], "at_once": 3, "move": 26.0},
	{"waves": ["hsh", "ggs"], "at_once": 2, "move": 26.0},
	{"waves": ["ggh", "hsgs", "ss"], "at_once": 3, "move": 0.0},
	{"waves": ["hgs", "cg"], "at_once": 2, "move": 26.0},
	{"waves": ["hhs", "ssgg"], "at_once": 3, "move": 26.0},
	{"waves": ["gsgs", "hhg"], "at_once": 2, "move": 26.0},
	{"waves": ["shs", "gsg", "hs"], "at_once": 3, "move": 40.0},
	{"waves": ["hhs", "gghs"], "at_once": 2, "move": 40.0},
	{"waves": ["ggs", "hh", "cs"], "at_once": 3, "move": 26.0},
]
const REGION_SIZE := 5
const UNLOCK_LEVEL := [0, 3, 6, 10]   # clearing this level opens the arrow for good (fire, ice, blast)

var mode := "survival"               # "survival" or "level"
var level := 1                       # campaign level, from 1
var gear := {"armor": 0, "bow": 0, "arm": 0, "heart": 0}
var owned := [true, false, false, false]   # arrows opened for good by the campaign
var armor := {"helmet": 1, "chest": 1, "greaves": 1}   # hits each worn piece still takes
var wave_n := 1
var wave_kills := 0
var wave_total := 0
var queue: Array = []                # archers of this wave still to come (TYPES keys)
var supply := false                  # between waves: time stands still until next_wave()
var rng := RandomNumberGenerator.new()
var difficulty := 1
var hp := MAX_HP
var arm := 100.0
var coins := 0
var kills := 0
var headshots := 0
var shots := 0
var hits := 0
var shield := 0                      # hits the shield still absorbs
var triple := 0                      # triple-arrow shots left
var over := false
var won := false                     # wave WIN_WAVE cleared: the run is won (paused until continue_endless())
var endless := false                 # kept going after winning
var break_t := 0.0                   # breather after a cleared wave: no archers
var time := 0.0
var spawn_t := 0.6
var enemies: Array = []              # {pos, hp, maxhp, reload, frozen, flash, dying, slot, type, helmet, plate, scale}
var arrows: Array = []               # {pos, prev, vel, owner, kind, stuck}
var bursts: Array = []               # {pos, t, r}: blast rings for drawing
var popups: Array = []               # {pos, text, t, head}
var events: Array = []               # "shoot","hit","head","kill","hurt","blast","shield","over" (the UI plays + clears)

func reset(diff: int = 1) -> void:
	difficulty = clampi(diff, 0, 2)
	hp = max_hp()
	arm = 100.0
	coins = 0
	kills = 0
	headshots = 0
	shots = 0
	hits = 0
	shield = 0
	triple = 0
	armor_full()
	mode = "survival"
	supply = false
	over = false
	won = false
	endless = false
	break_t = 0.0
	time = 0.0
	spawn_t = 0.6
	enemies.clear()
	arrows.clear()
	bursts.clear()
	popups.clear()
	events.clear()
	wave_n = 1
	_fill_wave()

## A campaign level, 1..LEVELS.size().
func reset_level(n: int, diff: int = 1) -> void:
	reset(diff)
	mode = "level"
	level = clampi(n, 1, LEVELS.size())
	_fill_wave()

func max_hp() -> float:
	return MAX_HP + 12.0 * int(gear.heart)

func armor_max() -> int:
	return 1 + int(gear.armor)

func armor_full() -> void:
	for p in PIECES:
		armor[p] = armor_max()

func armor_whole() -> bool:
	for p in PIECES:
		if int(armor[p]) < armor_max():
			return false
	return true

func arrow_damage() -> int:
	return 10 + 2 * int(gear.bow)

func arm_regen() -> float:
	return ARM_REGEN * (1.0 + 0.1 * int(gear.arm))

func region() -> int:
	return (level - 1) / REGION_SIZE if mode == "level" else mini((wave_n - 1) / 3, 3)

func waves_total() -> int:
	return (LEVELS[level - 1].waves as Array).size() if mode == "level" else WIN_WAVE

func level_archers() -> int:
	var n := 0
	for w in LEVELS[level - 1].waves:
		n += str(w).length()
	return n

## Headshots a level asks for its third star.
func star_heads() -> int:
	return maxi(1, int(ceil(level_archers() / 3.0)))

## Stars of a won level: won, half the health left, enough headshots.
func stars() -> int:
	return 1 + int(hp >= max_hp() * 0.5) + int(headshots >= star_heads())

func _fill_wave() -> void:
	queue.clear()
	wave_kills = 0
	if mode == "level":
		for ch in str(LEVELS[level - 1].waves[mini(wave_n, waves_total()) - 1]):
			queue.append(ch)
	else:
		for i in WAVE_SIZE:
			var roll := rng.randf()
			queue.append("h" if wave_n >= 7 and roll < 0.25 else ("g" if wave_n >= 4 and roll < 0.55 else "s"))
	wave_total = queue.size()

func at_once() -> int:
	var n: int = int(LEVELS[level - 1].at_once) if mode == "level" else mini(1 + wave_n / 3, 3 if wave_n <= WIN_WAVE else 4)
	return maxi(1, n - (1 if difficulty == 0 else 0))

## Leave the stop between waves: the next wave comes.
func next_wave() -> void:
	if supply:
		supply = false
		break_t = 0.8
		spawn_t = 0.0

## Save / resume (2026-12-13, owner: "make sure there's resume"): the run's numbers survive; the archers
## and arrows in the air do not (a fresh archer comes after a short calm, as after a wave break).
const SAVE_KEYS := ["difficulty", "hp", "arm", "coins", "kills", "headshots", "shots", "hits", "shield",
	"triple", "endless", "time", "mode", "level", "wave_n", "wave_kills", "supply"]

func to_dict() -> Dictionary:
	var d := {"v": 2, "armor": armor.duplicate()}
	for k in SAVE_KEYS:
		d[k] = get(k)
	var left := ""
	for e in enemies:
		if e.hp > 0:
			left += str(e.type)
	for q in queue:
		left += str(q)
	d["left"] = left
	return d

## gear / owned are set by the game before this (they live in the progress file, not in the run).
func from_dict(d: Dictionary) -> bool:
	var v := int(d.get("v", 0))
	if v < 1 or v > 2 or float(d.get("hp", 0.0)) <= 0.0:
		return false
	reset(int(d.get("difficulty", 1)))
	for k in SAVE_KEYS:
		if d.has(k):
			var cur = get(k)
			match typeof(cur):
				TYPE_INT:
					set(k, int(d[k]))
				TYPE_BOOL:
					set(k, bool(d[k]))
				TYPE_STRING:
					set(k, str(d[k]))
				_:
					set(k, float(d[k]))
	level = clampi(level, 1, LEVELS.size())
	hp = minf(hp, max_hp())
	if v == 1:   # a run saved before 2026-12-22: waves were kills / 5
		wave_n = 1 + kills / WAVE_SIZE
	else:
		for p in PIECES:
			armor[p] = clampi(int(d.get("armor", {}).get(p, armor_max())), 0, armor_max())
	var done := wave_kills
	_fill_wave()
	var left := str(d.get("left", ""))
	if v == 2 and left != "" and not supply:
		wave_kills = clampi(done, 0, wave_total)
		queue.clear()
		for ch in left:
			if TYPES.has(ch):
				queue.append(ch)
		wave_total = wave_kills + queue.size()
	break_t = 2.0
	spawn_t = 0.0
	return true

func wave() -> int:
	return wave_n

## Waves fully cleared so far.
func cleared() -> int:
	return wave_n - 1

## Archers still to defeat in the current wave.
func wave_left() -> int:
	return wave_total - wave_kills

## Keep playing after the win, endless, for a high score.
func continue_endless() -> void:
	if won and mode == "survival":
		won = false
		endless = true
		break_t = 0.1   # step() then opens the stop before the next wave

func is_unlocked(i: int) -> bool:
	return bool(owned[i]) or (mode == "survival" and kills >= UNLOCK_KILLS[i])

func alive_count() -> int:
	var n := 0
	for e in enemies:
		if e.hp > 0:
			n += 1
	return n

func can_draw() -> bool:
	return not over and not won and not supply and arm >= SHOT_COST

# ---------- player ----------

func launch_velocity(pull: Vector2) -> Vector2:
	var l := minf(pull.length(), PULL_MAX)
	return pull.normalized() * (350.0 + 5.8 * l)

func muzzle() -> Vector2:
	return PLAYER_FEET + Vector2(0, -72)

## pull = how far and which way the finger dragged back; the arrow flies the opposite way.
func fire_player(pull: Vector2, kind: int) -> bool:
	if not can_draw() or pull.length() < PULL_MIN or not is_unlocked(kind):
		return false
	var v := launch_velocity(pull)
	arm -= SHOT_COST
	shots += 1
	var spread := [0.0]
	if triple > 0:
		triple -= 1
		spread = [-0.09, 0.0, 0.09]
	for a in spread:
		var vv := v.rotated(a)
		arrows.append({"pos": muzzle() + vv.normalized() * 30.0, "prev": muzzle(), "vel": vv, "owner": 0,
			"kind": KINDS[kind], "stuck": -1.0})
	events.append("shoot")
	return true

## Points along the flight for the dotted aim guide.
func preview(pull: Vector2, n: int = 18, dt: float = 0.055) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := muzzle() + launch_velocity(pull).normalized() * 30.0
	var v := launch_velocity(pull)
	for i in n:
		v.y += G * dt
		p += v * dt
		out.append(p)
	return out

func buy(item: String) -> bool:
	if over or not PRICES.has(item) or coins < int(PRICES[item]):
		return false
	if item == "repair" and armor_whole():
		return false
	if item == "shield" and shield >= 3:
		return false
	coins -= int(PRICES[item])
	match item:
		"shield":
			shield = 3
		"triple":
			triple += 10
		"repair":
			armor_full()
	return true

func heal(frac: float) -> bool:
	if over or hp >= max_hp():
		return false
	hp = minf(max_hp(), hp + max_hp() * frac)
	return true

## Continue after a defeat (the kit's one help, STANDARDS §17; owner 2026-12-23): back on your feet with part
## of your health. The arrows in the air are gone and every archer starts a fresh reload, so the first
## second is not the last one again.
func revive(frac: float = 0.5) -> bool:
	if not over:
		return false
	over = false
	hp = max_hp() * frac
	arrows.clear()
	for e in enemies:
		e.reload = maxf(float(e.reload), _reload_time())
	return true

# ---------- enemies ----------

func _spawn() -> void:
	var used := {}
	for e in enemies:
		if e.hp > 0:
			used[e.slot] = true
	var free: Array = []
	for i in SLOTS.size():
		if not used.has(i):
			free.append(i)
	if free.is_empty():
		return
	var s: int = free[rng.randi() % free.size()]
	var ty := str(queue.pop_front())
	var def: Dictionary = TYPES[ty]
	# was: mini(2 + wave() / 3, 5) hits
	var mh: int = 10 * mini(2 + (wave_n - 1) / 3, 5) if mode == "survival" else 20 + 10 * (region() + 1) / 2
	mh += int(def.hp)
	enemies.append({"pos": slot_pos(s), "hp": mh, "maxhp": mh, "reload": _reload_time() * 0.7 + (1.0 if kills == 0 else 0.0),
		"frozen": 0.0, "flash": 0.0, "dying": -1.0, "slot": s, "windup": 0.0, "type": ty, "helmet": int(def.helmet),
		"plate": int(def.plate), "scale": float(def.scale)})

## Where a slot's island is now: in some levels they drift up and down.
func slot_pos(s: int) -> Vector2:
	var amp: float = float(LEVELS[level - 1].move) if mode == "level" else 0.0
	return SLOTS[s] + Vector2(0, sin(time * 0.7 + s * 1.9) * amp)

## 0..1: how far into the game this fight is (aim and reload get sharper with it).
func _edge() -> float:
	return float(level - 1) / (LEVELS.size() - 1) if mode == "level" else clampf((wave_n - 1) / 12.0, 0.0, 1.0)

func _reload_time() -> float:
	# was: randf_range(2.6, 4.2) / (1.0 + 0.05 * wave()), at least 1.3
	var base := rng.randf_range(2.6, 4.2) / (1.0 + 0.5 * _edge())
	return maxf(1.3, base) * float(RELOAD_MUL[difficulty]) / FIRE_RATE

## Low-arc launch angle (above horizontal, firing left) to reach `to` at speed v.
func solve_angle(from: Vector2, to: Vector2, v: float) -> float:
	var dx := absf(from.x - to.x)
	var h := from.y - to.y
	var a := G * dx * dx / (2.0 * v * v)
	var disc := dx * dx - 4.0 * a * (h + a)
	if disc < 0.0 or a == 0.0:
		return PI / 4.0
	return atan((dx - sqrt(disc)) / (2.0 * a))

func _enemy_shoot(e: Dictionary) -> void:
	var from: Vector2 = e.pos + Vector2(-8, -72) * float(e.scale)
	var target := PLAYER_FEET + Vector2(0, -62)
	# fast enough for the distance, on a readable arc (was 850-1050 whatever the distance)
	var v := sqrt(G * absf(from.x - target.x)) * rng.randf_range(1.06, 1.16)
	var err: float = lerpf(AIM_ERR[0], AIM_ERR[1], _edge()) * float(ERR_DEG[difficulty])
	for i in int(TYPES[e.type].arrows):
		var ang := solve_angle(from, target, v) + deg_to_rad(rng.randfn(0.0, err))
		var vel := Vector2(-cos(ang), -sin(ang)) * v
		arrows.append({"pos": from + vel.normalized() * 26.0, "prev": from, "vel": vel, "owner": 1, "kind": "normal", "stuck": -1.0})
	events.append("shoot")

# ---------- step ----------

func step(dt: float) -> void:
	if over or won or supply:
		return
	time += dt
	arm = minf(100.0, arm + arm_regen() * dt)
	if break_t > 0.0:
		break_t -= dt
		if break_t <= 0.0 and wave_left() <= 0:   # the banner is over: the stop between waves
			wave_n += 1
			_fill_wave()
			supply = true
			return
	if break_t <= 0.0 and not queue.is_empty() and alive_count() < at_once():
		spawn_t -= dt
		if spawn_t <= 0.0:
			_spawn()
			spawn_t = 1.8   # was 1.2
	for e in enemies:
		var at := slot_pos(int(e.slot))
		var by: Vector2 = at - e.pos
		e.pos = at
		if by.y != 0.0:
			for a in arrows:
				if a.stuck >= 0.0 and int(a.get("on", -1)) == int(e.slot):
					a.pos += by
	for e in enemies:
		e.flash = maxf(0.0, e.flash - dt)
		if e.hp <= 0:
			e.dying -= dt
			continue
		e.windup = 0.0
		if e.frozen > 0.0:
			e.frozen -= dt
			continue
		e.reload -= dt
		if e.reload < 0.9:   # was 0.5: the draw shows earlier, so a shot can be seen coming
			e.windup = 1.0 - maxf(e.reload, 0.0) / 0.9
		if e.reload <= 0.0:
			_enemy_shoot(e)
			e.reload = _reload_time()
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].hp <= 0 and enemies[i].dying <= 0.0:
			enemies.remove_at(i)
	for sub in 3:
		_step_arrows(dt / 3.0)
	for i in range(arrows.size() - 1, -1, -1):
		var a = arrows[i]
		if a.stuck >= 0.0:
			a.stuck += dt
			if a.stuck > 1.4:
				arrows.remove_at(i)
		elif a.pos.x < -120.0 or a.pos.x > W + 120.0 or a.pos.y > H + 120.0:
			arrows.remove_at(i)
	settle(dt, false)

## What only fades: falling archers, blast rings, numbers. The game also calls it while time stands still.
func settle(dt: float, bodies: bool = true) -> void:
	if bodies:
		for i in range(enemies.size() - 1, -1, -1):
			if enemies[i].hp <= 0:
				enemies[i].flash = 0.0
				enemies[i].dying -= dt
				if enemies[i].dying <= 0.0:
					enemies.remove_at(i)
	for i in range(bursts.size() - 1, -1, -1):
		bursts[i].t += dt
		if bursts[i].t > 0.4:
			bursts.remove_at(i)
	for i in range(popups.size() - 1, -1, -1):
		popups[i].t += dt
		if popups[i].t > 0.9:
			popups.remove_at(i)

func _step_arrows(dt: float) -> void:
	for a in arrows:
		if a.stuck >= 0.0:
			continue
		a.prev = a.pos
		a.vel.y += G * dt
		a.pos += a.vel * dt
		if a.owner == 0:
			for e in enemies:
				if e.hp <= 0:
					continue
				var part := _hit_part(a, e.pos, float(e.scale))
				if part != "":
					_hit_enemy(a, e, part)
					break
		else:
			var part2 := _hit_part(a, PLAYER_FEET)
			if part2 != "":
				_hit_player(a, part2)
				continue
		if a.stuck < 0.0 and _hits_island(a.pos):
			a.stuck = 0.0
			if a.kind == "blast" and a.owner == 0:
				_explode(a.pos)

func _hits_island(p: Vector2) -> bool:
	if Rect2(PLAYER_FEET.x - 140, PLAYER_FEET.y, 280, 50).has_point(p):
		return true
	for e in enemies:
		if Rect2(e.pos.x - 110, e.pos.y, 220, 44).has_point(p):
			return true
	return false

## "head", "body", "legs" or "" for an arrow against a stickman standing at `feet`.
func _hit_part(a: Dictionary, feet: Vector2, k_size: float = 1.0) -> String:
	for k in 4:
		var p: Vector2 = a.prev.lerp(a.pos, float(k + 1) / 4.0)
		if p.distance_to(feet + Vector2(0, -104) * k_size) <= (HEAD_R + 3.0) * k_size:
			return "head"
		if Rect2(feet.x - 17 * k_size, feet.y - 88 * k_size, 34 * k_size, 88 * k_size).has_point(p):
			return "legs" if p.y > feet.y - 44 * k_size else "body"
	return ""

func _hit_enemy(a: Dictionary, e: Dictionary, part: String) -> void:
	a.stuck = 0.0
	a["on"] = int(e.slot)
	hits += 1
	e.flash = 0.2
	var head: bool = part == "head"
	var dmg: int = int(TYPES[e.type].head) if head else arrow_damage() * (2 if a.kind == "fire" else 1)
	# their armour, like yours, takes the hit and comes off
	if head and int(e.helmet) > 0:
		e.helmet -= 1
		dmg = arrow_damage() / 2
		events.append("clang")
		if int(e.helmet) == 0:
			events.append("drop:helmet:%d" % int(e.slot))
		head = false
	elif part == "body" and int(e.plate) > 0:
		e.plate -= 1
		dmg = dmg / 2
		events.append("clang")
		if int(e.plate) == 0:
			events.append("drop:chest:%d" % int(e.slot))
	if a.kind == "ice":
		e.frozen = 2.5
	if a.kind == "blast":
		_explode(a.pos)
		dmg = 0 if not head else dmg
	_damage_enemy(e, dmg, head)

func _damage_enemy(e: Dictionary, dmg: int, head: bool) -> void:
	if e.hp <= 0 or dmg <= 0:
		return
	e.hp -= dmg
	if head:
		headshots += 1   # was counted on kills only; a captain takes more than one
	if e.hp <= 0:
		e.hp = 0
		e.dying = 0.6
		kills += 1
		wave_kills += 1
		var pay := int(roundf((COIN_KILL * float(TYPES[e.type].coin) + (COIN_HEAD if head else 0)) * float(COIN_MUL[difficulty]) / 10.0)) * 10
		coins += pay
		popups.append({"pos": e.pos + Vector2(0, -130), "text": "HEADSHOT" if head else "", "coins": pay, "t": 0.0, "head": head})
		events.append("kill")
		if wave_left() <= 0:
			_clear_wave()
	else:
		popups.append({"pos": e.pos + Vector2(0, -130), "text": "HEADSHOT" if head else "-%d" % dmg, "t": 0.0, "head": head})
		events.append("head" if head else "hit")

## The wave is beaten: enemy arrows in the air vanish, the player gets coins, health and a stop.
func _clear_wave() -> void:
	# Called from inside the arrow loop: mark them spent (gone next step), never remove here.
	for a in arrows:
		if a.owner == 1 and a.stuck < 0.0:
			a.stuck = 1.4
	coins += wave_bonus()
	hp = minf(max_hp(), hp + WAVE_HEAL)
	spawn_t = 0.0
	if wave_n == waves_total() and not endless:
		won = true
		events.append("won")
		return
	break_t = WAVE_BREAK
	events.append("wave_clear")

func wave_bonus() -> int:
	return WAVE_BONUS * wave_n

func _explode(at: Vector2) -> void:
	bursts.append({"pos": at, "t": 0.0, "r": 110.0})
	events.append("blast")
	for e in enemies:
		if e.hp > 0 and (e.pos + Vector2(0, -50)).distance_to(at) <= 110.0:
			_damage_enemy(e, arrow_damage() * 2, false)

func _hit_player(a: Dictionary, part: String) -> void:
	a.stuck = 0.0
	if shield > 0:
		shield -= 1
		events.append("shield")
		popups.append({"pos": PLAYER_FEET + Vector2(0, -130), "text": "BLOCK", "t": 0.0, "head": false})
		return
	# (was: a bought helmet halved headshots) the piece worn there takes the whole hit
	var piece := str(PIECE_OF[part])
	if int(armor[piece]) > 0:
		armor[piece] -= 1
		events.append(("break:" if int(armor[piece]) == 0 else "crack:") + piece)
		popups.append({"pos": PLAYER_FEET + Vector2(0, -130), "text": "ARMOR", "t": 0.0, "head": false})
		return
	var dmg: float = PART_DMG[part]
	hp -= dmg
	events.append("hurt")
	popups.append({"pos": PLAYER_FEET + Vector2(0, -130), "text": "-%d" % int(dmg), "t": 0.0, "head": false})
	if hp <= 0.0:
		hp = 0.0
		over = true
		events.append("over")

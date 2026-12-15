extends RefCounted

## Sky Archers: real-time stickman archery on floating islands. No turns: archers on
## the other islands reload and shoot at you while you pull back, aim and fire.
## Pure logic (no Nodes), headless-testable. World is 1280 x 720 units, y points down.

const W := 1280.0
const H := 720.0
const G := 1100.0                    # gravity, units/s^2
const PLAYER_FEET := Vector2(230.0, 560.0)
const SLOTS := [Vector2(780, 560), Vector2(1010, 430), Vector2(1170, 300), Vector2(900, 270), Vector2(1160, 590)]
const MAX_HP := 100.0
const SHOT_COST := 34.0              # arm power per shot
const ARM_REGEN := 42.0              # arm power per second
const PULL_MAX := 170.0              # longest pull, world units
const PULL_MIN := 26.0
const KINDS := ["normal", "fire", "ice", "blast"]
const UNLOCK_KILLS := [0, 5, 12, 22]  # kills in this run that open each arrow
const COIN_KILL := 100
const COIN_HEAD := 50
const PRICES := {"shield": 300, "triple": 250, "helmet": 200}
const ERR_DEG := [1.6, 1.0, 0.6]     # enemy aim error multiplier by difficulty (Easy, Normal, Hard)
const RELOAD_MUL := [1.35, 1.0, 0.75]
const HEAD_R := 17.0
## A clear goal (owner 2026-12-11: "its unclear what you have to do... just kill them nonstop
## til u die?"): the run is WIN_WAVE waves of WAVE_SIZE archers. Clearing a wave sends the
## rest of that wave's archers home, gives a short breather, coins and some health back.
## Clearing wave WIN_WAVE wins the run; the player may then keep going, endless, for a record.
const WAVE_SIZE := 5
const WIN_WAVE := 10
const WAVE_BREAK := 3.5              # seconds of calm after a wave is cleared
const WAVE_BONUS := 40               # coins per cleared wave, times the wave number
const WAVE_HEAL := 20.0              # health back after each cleared wave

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
var helmet := false
var over := false
var won := false                     # wave WIN_WAVE cleared: the run is won (paused until continue_endless())
var endless := false                 # kept going after winning
var break_t := 0.0                   # breather after a cleared wave: no archers
var time := 0.0
var spawn_t := 0.6
var enemies: Array = []              # {pos, hp, maxhp, reload, frozen, flash, dying, slot}
var arrows: Array = []               # {pos, prev, vel, owner, kind, stuck}
var bursts: Array = []               # {pos, t, r}: blast rings for drawing
var popups: Array = []               # {pos, text, t, head}
var events: Array = []               # "shoot","hit","head","kill","hurt","blast","shield","over" (the UI plays + clears)

func reset(diff: int = 1) -> void:
	difficulty = clampi(diff, 0, 2)
	hp = MAX_HP
	arm = 100.0
	coins = 0
	kills = 0
	headshots = 0
	shots = 0
	hits = 0
	shield = 0
	triple = 0
	helmet = false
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

## Save / resume (2026-12-13, owner: "make sure there's resume"): the run's numbers survive; the archers
## and arrows in the air do not (a fresh archer comes after a short calm, as after a wave break).
const SAVE_KEYS := ["difficulty", "hp", "arm", "coins", "kills", "headshots", "shots", "hits", "shield",
	"triple", "helmet", "endless", "time"]

func to_dict() -> Dictionary:
	var d := {"v": 1}
	for k in SAVE_KEYS:
		d[k] = get(k)
	return d

func from_dict(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 1 or float(d.get("hp", 0.0)) <= 0.0:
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
				_:
					set(k, float(d[k]))
	break_t = 2.0
	spawn_t = 0.0
	return true

func wave() -> int:
	return 1 + kills / WAVE_SIZE

## Waves fully cleared so far.
func cleared() -> int:
	return kills / WAVE_SIZE

## Archers still to defeat in the current wave.
func wave_left() -> int:
	return WAVE_SIZE - kills % WAVE_SIZE

## Keep playing after the win, endless, for a high score.
func continue_endless() -> void:
	if won:
		won = false
		endless = true

func is_unlocked(i: int) -> bool:
	return kills >= UNLOCK_KILLS[i]

func alive_count() -> int:
	var n := 0
	for e in enemies:
		if e.hp > 0:
			n += 1
	return n

func can_draw() -> bool:
	return not over and not won and arm >= SHOT_COST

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
func preview(pull: Vector2, n: int = 14, dt: float = 0.055) -> PackedVector2Array:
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
	if item == "helmet" and helmet:
		return false
	coins -= int(PRICES[item])
	match item:
		"shield":
			shield += 3
		"triple":
			triple += 10
		"helmet":
			helmet = true
	return true

func heal(frac: float) -> bool:
	if over or hp >= MAX_HP:
		return false
	hp = minf(MAX_HP, hp + MAX_HP * frac)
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
	var mh := mini(2 + wave() / 3, 5)
	enemies.append({"pos": SLOTS[s], "hp": mh, "maxhp": mh, "reload": _reload_time() * 0.7, "frozen": 0.0,
		"flash": 0.0, "dying": -1.0, "slot": s, "windup": 0.0})

func _reload_time() -> float:
	var base := rng.randf_range(2.6, 4.2) / (1.0 + 0.05 * wave())
	return maxf(1.3, base) * float(RELOAD_MUL[difficulty])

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
	var from: Vector2 = e.pos + Vector2(-8, -72)
	var target := PLAYER_FEET + Vector2(0, -62)
	var v := rng.randf_range(850.0, 1050.0)
	var err: float = maxf(1.0, 7.0 - 0.5 * wave()) * float(ERR_DEG[difficulty])
	var ang := solve_angle(from, target, v) + deg_to_rad(rng.randfn(0.0, err))
	var vel := Vector2(-cos(ang), -sin(ang)) * v
	arrows.append({"pos": from + vel.normalized() * 26.0, "prev": from, "vel": vel, "owner": 1, "kind": "normal", "stuck": -1.0})
	events.append("shoot")

# ---------- step ----------

func step(dt: float) -> void:
	if over or won:
		return
	time += dt
	arm = minf(100.0, arm + ARM_REGEN * dt)
	break_t = maxf(0.0, break_t - dt)
	var want := mini(1 + kills / 4, 4)
	if break_t <= 0.0 and alive_count() < want:
		spawn_t -= dt
		if spawn_t <= 0.0:
			_spawn()
			spawn_t = 1.2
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
		if e.reload < 0.5:
			e.windup = 1.0 - maxf(e.reload, 0.0) / 0.5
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
				var part := _hit_part(a, e.pos)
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

## "head", "body" or "" for an arrow against a stickman standing at `feet`.
func _hit_part(a: Dictionary, feet: Vector2) -> String:
	for k in 4:
		var p: Vector2 = a.prev.lerp(a.pos, float(k + 1) / 4.0)
		if p.distance_to(feet + Vector2(0, -104)) <= HEAD_R + 3.0:
			return "head"
		if Rect2(feet.x - 17, feet.y - 88, 34, 88).has_point(p):
			return "body"
	return ""

func _hit_enemy(a: Dictionary, e: Dictionary, part: String) -> void:
	a.stuck = 0.0
	hits += 1
	e.flash = 0.2
	var head: bool = part == "head"
	var dmg: int = 99 if head else (2 if a.kind == "fire" else 1)
	if a.kind == "ice":
		e.frozen = 2.5
	if a.kind == "blast":
		_explode(a.pos)
		dmg = 0 if not head else 99
	_damage_enemy(e, dmg, head)

func _damage_enemy(e: Dictionary, dmg: int, head: bool) -> void:
	if e.hp <= 0 or dmg <= 0:
		return
	e.hp -= dmg
	popups.append({"pos": e.pos + Vector2(0, -130), "text": "HEADSHOT" if head else "-%d" % dmg, "t": 0.0, "head": head})
	if e.hp <= 0:
		e.dying = 0.6
		kills += 1
		coins += COIN_KILL + (COIN_HEAD if head else 0)
		if head:
			headshots += 1
		events.append("kill")
		if kills % WAVE_SIZE == 0:
			_clear_wave()
	else:
		events.append("head" if head else "hit")

## The wave is beaten: the rest of its archers retreat (they count for nothing), enemy
## arrows in the air vanish, and the player gets a breather, coins and health.
func _clear_wave() -> void:
	var n := cleared()
	for e in enemies:
		if e.hp > 0:
			e.hp = 0
			e.dying = 0.6
	# Called from inside the arrow loop: mark them spent (gone next step), never remove here.
	for a in arrows:
		if a.owner == 1 and a.stuck < 0.0:
			a.stuck = 1.4
	coins += WAVE_BONUS * n
	hp = minf(MAX_HP, hp + WAVE_HEAL)
	break_t = WAVE_BREAK
	spawn_t = 0.0
	events.append("wave_clear")
	if n == WIN_WAVE and not endless:
		won = true
		events.append("won")

func _explode(at: Vector2) -> void:
	bursts.append({"pos": at, "t": 0.0, "r": 110.0})
	events.append("blast")
	for e in enemies:
		if e.hp > 0 and (e.pos + Vector2(0, -50)).distance_to(at) <= 110.0:
			_damage_enemy(e, 2, false)

func _hit_player(a: Dictionary, part: String) -> void:
	a.stuck = 0.0
	if shield > 0:
		shield -= 1
		events.append("shield")
		popups.append({"pos": PLAYER_FEET + Vector2(0, -130), "text": "BLOCK", "t": 0.0, "head": false})
		return
	var dmg := 28.0 if part == "head" else 14.0
	if helmet and part == "head":
		dmg *= 0.5
	hp -= dmg
	events.append("hurt")
	popups.append({"pos": PLAYER_FEET + Vector2(0, -130), "text": "-%d" % int(dmg), "t": 0.0, "head": false})
	if hp <= 0.0:
		hp = 0.0
		over = true
		events.append("over")

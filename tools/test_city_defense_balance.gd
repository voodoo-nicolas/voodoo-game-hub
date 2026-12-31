extends SceneTree

## City Defense RELOADED balance check (owner 2026-12-11: "level 4 is pretty hard").
## A plain aim-bot plays every mission from its own starting coins: it taps the
## lowest threat (bomb, missile or plane) up to TAPS_PER_S times a second with a
## little aim error, and between waves spends its coins like a careful player
## (cannons first, then upgrades, auto guns, flak). Prints the win rate and the
## city left per mission over SEEDS seeds. Read-only: no saves are touched.
##   godot --headless --path . --script res://tools/test_city_defense_balance.gd
## Optional after `--`: missions (1-6, comma list) seeds taps-per-second aim-error,
## e.g. `-- 3,4,5 40 2 40` = 40 games each of missions 3-5 by a slower, less exact
## player; a 5th word sets the field, `1532x556` = the PC window (planes stay over
## town about twice as long there, bombs fall less far). Two runs with different missions can go side by side.
## A 6th word picks the player (owner 2026-12-30: "far too easy ... just sit back and watch your defences"):
## `aim` (the default, above) or `idle5` = taps only until five automatic defences stand, then never again,
## and puts every coin into them; `coast` = plays like `aim`, then sits back for the last 40% of the waves and the boss. An idle player should lose from the middle missions on. A 7th word is the
## difficulty (0 Easy, 1 Normal, 2 Hard; default 1).

const E = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")
const View = preload("res://scripts/games/city_defense/city_defense_view.gd")
var SEEDS := 12
var TAPS_PER_S := 3.0
var AIM_ERR := 22.0
var FIELD := Vector2(720, 1280)
var IDLE := false
var IDLE_AT := 3
var COAST := false
var DIFF := 1
const AUTOMATIC := ["auto", "drone", "tower", "flak", "sam"]

func _automatic(e) -> int:
	var n := 0
	for s in e.slots:
		if s.kind in AUTOMATIC:
			n += 1
	return n

## The idle player: automatic guns on every pad, the best on offer first, then upgrades.
func _spend_idle(e) -> void:
	var again := true
	while again:
		again = false
		for i in e.slots.size():
			if e.slots[i].kind != "":
				continue
			for k in ["tower", "sam", "auto", "drone", "flak"]:
				if e.build(i, k):
					again = true
					break
			if again:
				break
		if again:
			continue
		var best := -1
		var best_c := 1 << 30
		for i in e.slots.size():
			var c: int = e.upgrade_cost(i)
			if e.slots[i].kind in AUTOMATIC and c > 0 and c < best_c and c <= e.coins:
				best_c = c
				best = i
		if best >= 0 and e.upgrade(best):
			again = true

func _spend(e) -> void:
	var order := ["cannon", "auto", "flak", "civil", "drone", "sam"]
	# A person also uses the rooftops, the fire crew and flares (2026-12-30); the bot didn't, and lost missions people win.
	if e.wave >= 1:
		for i in range(e.n_ground, e.slots.size()):
			if e.slots[i].kind == "" and e.coins >= 220:
				e.build(i, "tower")
		if e.coins >= 320:
			e.buy_crew()
		while e.flares < 3 and e.coins >= 120 and e.buy_flare():
			pass
	var again := true
	while again:
		again = false
		# Fill empty ground pads with cannons until there are 3, then the next kind on offer.
		var n_cannon := 0
		for s in e.slots:
			if s.kind == "cannon":
				n_cannon += 1
		for i in e.n_ground:
			if e.slots[i].kind != "":
				continue
			for k in order:
				if k == "cannon" and n_cannon >= 3:
					continue
				if k in e.builds() and e.allowed(i, k) and e.build(i, k):
					again = true
					break
			if again:
				break
		if again:
			continue
		var best := -1
		var best_c := 1 << 30
		for i in e.slots.size():
			var c: int = e.upgrade_cost(i)
			if c > 0 and c < best_c and c <= e.coins:
				best_c = c
				best = i
		if best >= 0 and e.upgrade(best):
			again = true

func _target(e, rng: RandomNumberGenerator):
	var best = null
	var best_vel := Vector2.ZERO
	var best_y := -INF
	for p in e.projs:
		if p.p.y > best_y and p.p.y < e.ground - 120.0:
			best_y = p.p.y
			best = p.p
			best_vel = p.get("v", Vector2.ZERO)
	for p in e.planes:   # a diver on its way down is a falling threat too
		if p.get("dive") != null and p.p.y > best_y and p.p.y < e.ground - 120.0:
			best_y = p.p.y
			best = p.p
			best_vel = (p.dive - p.p).normalized() * E.DIVE_SPEED * e.speed_k()
	# Nothing low yet: the planes first, a jammer before the others.
	if best == null or best_y < e.ground * 0.45:
		for p in e.planes:
			if p.kind == "jammer" and p.p.x > 0.0 and p.p.x < e.size.x:
				best = p.p
				best_vel = Vector2(float(p.dir) * float(E.PLANES.jammer.speed) * e.speed_k(), 0.0)
	if best == null:
		for p in e.planes:
			if p.p.x > 0.0 and p.p.x < e.size.x:
				best = p.p
				best_vel = Vector2(float(p.dir) * float((E.BOSSES[p.kind] if p.boss else E.PLANES[p.kind]).speed) * e.speed_k(), 0.0)
				break
	if best == null:
		return null
	# Lead the target by the shell's flight time from the middle of the ground.
	var fly: float = Vector2(e.size.x * 0.5, e.ground).distance_to(best) / 700.0
	return best + best_vel * fly + Vector2(rng.randf_range(-AIM_ERR, AIM_ERR), rng.randf_range(-AIM_ERR, AIM_ERR))

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var only: Array = range(E.MISSIONS.size())
	if a.size() > 0:
		only = Array(a[0].split(",")).map(func(x): return int(x) - 1)
	if a.size() > 1:
		SEEDS = int(a[1])
	if a.size() > 2:
		TAPS_PER_S = float(a[2])
	if a.size() > 3:
		AIM_ERR = float(a[3])
	if a.size() > 4:
		FIELD = Vector2(float(a[4].get_slice("x", 0)), float(a[4].get_slice("x", 1)))
	COAST = a.size() > 5 and a[5] == "coast"
	IDLE = a.size() > 5 and a[5].begins_with("idle")
	if IDLE and a[5].length() > 4:
		IDLE_AT = int(a[5].substr(4))
	if a.size() > 6:
		DIFF = int(a[6])
	for m in only:
		var clock := Time.get_ticks_msec()
		var wins := 0
		var city := 0
		var reached := 0
		for sd in SEEDS:
			var e = E.new()
			if "difficulty" in e:
				e.difficulty = DIFF
			e.reset(m, FIELD, 100 + sd)
			e.place_roofs(View.lay_out(m, FIELD, e.ground)[2])   # the roofs of the town on the screen
			var rng := RandomNumberGenerator.new()
			rng.seed = 900 + sd
			var t := 0.0
			var tap := 0.0
			var was_prep := false
			while t < 900.0 and e.can_play():
				if e.state == "prep" and not was_prep:
					if IDLE:
						_spend_idle(e)
					else:
						_spend(e)
				was_prep = e.state == "prep"
				if was_prep and e.prep_t > 0.5:
					# Nothing flies in a build break (only fires and repairs tick): bigger steps.
					e.step(0.25)
					t += 0.25
					continue
				e.step(1.0 / 30.0)
				tap -= 1.0 / 30.0
				if tap <= 0.0 and not (IDLE and _automatic(e) >= IDLE_AT) and not (COAST and e.wave > e.waves() * 0.6):
					if e.flares > 0 and e.missiles_in_air() >= 5:
						e.use_flare()
					var at = _target(e, rng)
					if at != null:
						e.fire(at)
					tap = 1.0 / TAPS_PER_S
				t += 1.0 / 30.0
			if e.state == "won":
				wins += 1
				city += e.integrity
			reached += e.wave
		print("mission %d %-16s won %2d/%d  avg city left (wins) %3d%%  avg wave reached %.1f  (%.0f s to compute)" % [m + 1, E.MISSIONS[m].name,
			wins, SEEDS, city / maxi(1, wins), float(reached) / SEEDS, (Time.get_ticks_msec() - clock) / 1000.0])
	quit(0)

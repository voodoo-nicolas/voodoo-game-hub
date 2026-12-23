extends SceneTree

## Stonewater round 2 (2026-12-22): movement weight, jump feel, rival wolves' tactics, the herd's leader.
## Engine only: writes no user:// files.
## godot --headless --path . --script res://tools/test_wolf_feel.gd

const E = preload("res://scripts/games/wolf_pack/wolf_pack_engine.gd")
const D = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")

var fails := 0
const DT := 1.0 / 60.0

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + msg)

func world(rank: int):
	var e = E.new()
	e.start(D.MAPS.home, D.WORLD_MISSION, rank, D.campaign_role(rank), D.rank(rank).roster)
	return e

func names(evs: Array) -> Array:
	var out: Array = []
	for ev in evs:
		out.append(str(ev[0]))
	return out

## A clear, flat, dry spot with no animal near (rocks, water and prey would muddle the timings).
func open_spot(e) -> Vector2:
	var best := Vector2(e.den)
	for i in 400:
		var p := Vector2(e.rng.randf_range(2000.0, e.W - 2000.0), e.rng.randf_range(2000.0, e.H - 2000.0))
		if e.terrain.water_at(p) > 0.01 or e.ground_speed(p) < 0.99 or absf(e.slope_mult(p, Vector2.RIGHT) - 1.0) > 0.03:
			continue
		var ok := true
		for a in e.herd:
			if (a.p as Vector2).distance_to(p) < 2200.0:
				ok = false
				break
		if ok and e._move(p, Vector2(300, 0), 1.0, true).distance_to(p + Vector2(300, 0)) < 1.0:
			return p
	return best

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var e = world(0)
	e.pack.clear()
	var spot: Vector2 = open_spot(e)
	e.hero.p = spot
	e.hero.v = Vector2.ZERO

	# --- weight: it gathers speed slower than it stops
	var go := 0
	while (e.hero.v as Vector2).length() < 0.9 * E.TROT * float(e.hero_stats().speed) and go < 600:
		e.step(DT, {"move": Vector2.RIGHT})
		go += 1
	var top: float = (e.hero.v as Vector2).length()
	var stop := 0
	while (e.hero.v as Vector2).length() > 0.1 * top and stop < 600:
		e.step(DT, {})
		stop += 1
	check(go > stop and go < 40 and stop >= 6, "the wolf takes %d frames to reach a trot and %d to stop (heavier start, quick stop)" % [go, stop])
	# --- it leans into a turn
	for _i in 30:
		e.step(DT, {"move": Vector2.RIGHT})
	var lean_max := 0.0
	for i in 20:
		e.step(DT, {"move": Vector2.RIGHT.rotated(0.1 * float(i + 1))})
		lean_max = maxf(lean_max, absf(float(e.hero.get("lean", 0.0))))
	check(lean_max > 0.15 and lean_max <= 1.0, "it leans into a turn (%.2f)" % lean_max)
	for _i in 40:
		e.step(DT, {"move": Vector2.RIGHT})
	check(absf(float(e.hero.lean)) < 0.05, "and straightens up running straight")

	# --- jump: a held press is the full hop, a tap a short one; the fall is quicker than the rise
	e.hero.p = spot
	e.hero.stam = e.hero.max_stam
	var evs: Array = []
	var hs: Array = []
	evs.append_array(e.step(DT, {"bite": true}))
	while e.jump_t > 0.0 and hs.size() < 200:
		hs.append(e.jump_h())
		evs.append_array(e.step(DT, {"bite": true}))
	var peak_i := 0
	for i in hs.size():
		if float(hs[i]) > float(hs[peak_i]):
			peak_i = i
	check("jump" in names(evs) and "land" in names(evs), "a press with nothing near is a hop that lands")
	check(float(hs[peak_i]) > 0.97 and peak_i < hs.size() / 2, "the full hop peaks before its middle (frame %d of %d): up fast, down faster" % [peak_i, hs.size()])
	e.step(DT, {})
	e.step(DT, {})
	var hs2: Array = []
	e.step(DT, {"bite": true})
	while e.jump_t > 0.0 and hs2.size() < 200:
		hs2.append(e.jump_h())
		e.step(DT, {})
	var top2 := 0.0
	for v in hs2:
		top2 = maxf(top2, float(v))
	check(hs2.size() < hs.size() - 3 and top2 < 0.9, "a tap is a short hop (%d frames, height %.2f against %d frames)" % [hs2.size(), top2, hs.size()])
	# --- a Bite pressed in the air happens on landing
	e.step(DT, {})
	e.step(DT, {})
	e.hero.stam = e.hero.max_stam
	evs = []
	evs.append_array(e.step(DT, {"bite": true}))
	var f := 0
	var landed := false
	while e.jump_t > 0.0 and f < 200:
		f += 1
		var press: bool = not landed and (f < 6 or (e.jump_t < 0.1 and e.jump_t > 0.04))   # held, let go, tapped again just before landing
		var got0: Array = e.step(DT, {"bite": press})
		landed = landed or "land" in names(got0)
		evs.append_array(got0)
	for _i in 4:
		evs.append_array(e.step(DT, {}))
	check(names(evs).count("jump") == 2, "a Bite tapped just before landing is kept: it jumps again on touching down (%d jumps)" % names(evs).count("jump"))

	# --- a rival wolf: shows its attack, lunges straight, misses a wolf that jumps, and is open afterwards
	while e.jump_t > 0.0:
		e.step(DT, {})
	e.hero.p = spot
	e.hero.hp = e.hero.max_hp
	e.rivals.clear()
	e._spawn_rival(spot + Vector2(300, 0), false, "roam", spot)
	var r: Dictionary = e.rivals[0]
	evs = []
	var tele_f := -1
	var lunge_f := -1
	var hurt_f := -1
	for i in 600:
		var got: Array = names(e.step(DT, {}))
		if "tele" in got and tele_f < 0:
			tele_f = i
		if "lunge" in got and lunge_f < 0:
			lunge_f = i
		if "kick" in got and hurt_f < 0:
			hurt_f = i
			break
	check(tele_f > 0 and lunge_f > tele_f and hurt_f > lunge_f, "the rival closes, shows its attack, lunges, bites (frames %d, %d, %d)" % [tele_f, lunge_f, hurt_f])
	check(absf(float(lunge_f - tele_f) * DT - e._tele_time(false)) < 0.06, "the warning lasts %.2f s at this rank" % e._tele_time(false))
	check(e._tele_time(false) > world_tele(5) and e._tele_time(true) > e._tele_time(false), "shorter at a higher rank, longer for a boss")
	# stand still again, but jump as it lunges
	e.hero.hp = e.hero.max_hp
	e.hero.inv = 0.0
	var hp0: float = e.hero.hp
	var dodged := false
	var open_seen := false
	for i in 900:
		var jumping: bool = str(r.get("st", "")) == "lunge"
		var got: Array = names(e.step(DT, {"bite": jumping}))
		if "dodge" in got:
			dodged = true
		if dodged and str(r.get("st", "")) == "recover":
			open_seen = true
			break
	check(dodged and e.hero.hp == hp0 and e.dodges == 1, "a jump as it lunges and it misses (hp %.0f of %.0f)" % [e.hero.hp, hp0])
	check(open_seen and float(r.st_t) > E.RIVAL_RECOVER, "the miss leaves it off balance for longer")
	while e.jump_t > 0.0:
		e.step(DT, {})
	r.st = "recover"
	r.st_t = 1.0
	r.p = (e.hero.p as Vector2) + Vector2(50, 0)
	e.hero_bite_t = 0.0
	var rhp: float = r.hp
	e.step(DT, {})
	var got2: Array = names(e.step(DT, {"bite": true}))
	check("crit" in got2 and absf((rhp - float(r.hp)) - float(e.hero_stats().bite) * E.RIVAL_OPEN_K) < 0.01, "a bite while it is off balance counts %.1fx (%.1f)" % [E.RIVAL_OPEN_K, rhp - float(r.hp)])
	check(float(r.stun_t) > 0.0, "and it flinches")
	# a bite breaks a wind-up
	r.hp = r.max_hp
	r.st = "windup"
	r.st_t = 0.4
	r.p = (e.hero.p as Vector2) + Vector2(50, 0)
	e.hero_bite_t = 0.0
	e.step(DT, {})
	e.step(DT, {"bite": true})
	check(str(r.st) == "recover", "a bite during the warning breaks the attack off")

	# --- three rivals: they come from different sides and do not all attack at once
	e.rivals.clear()
	e.hero.p = spot
	for i in 3:
		e._spawn_rival(spot + Vector2(420, -20 + 20 * i), false, "roam", spot)
	var most_busy := 0
	var spread := 0.0
	for i in 420:
		e.hero.hp = e.hero.max_hp
		e.hero.down_t = 0.0
		e.hero.p = spot
		e.step(DT, {})
		var busy := 0
		var angs: Array = []
		for rr in e.rivals:
			if rr.alive:
				if str(rr.get("st", "")) in ["windup", "lunge"]:
					busy += 1
				angs.append(((rr.p as Vector2) - spot).angle())
		most_busy = maxi(most_busy, busy)
		if i > 200 and angs.size() == 3:
			var far := 0.0
			for a in angs:
				for b in angs:
					far = maxf(far, absf(angle_difference(a, b)))
			spread = maxf(spread, far)
	check(most_busy == 1, "at this rank one attacks at a time (%d)" % most_busy)
	check(spread > 1.6, "they take different sides (widest gap %.0f degrees)" % rad_to_deg(spread))

	# --- the herd's leader
	var e2 = world(4)
	var by_g := {}
	for a in e2.herd:
		if bool(a.get("prime", false)):
			by_g[int(a.g)] = int(by_g.get(int(a.g), 0)) + 1
			if bool(a.weak) or bool((D.SPECIES[a.sp] as Dictionary).get("small", false)):
				check(false, "a leader is a healthy big animal")
	var ones := true
	for g in by_g:
		ones = ones and int(by_g[g]) == 1
	check(by_g.size() >= 5 and ones, "big herds have one leader each (%d herds)" % by_g.size())
	var lead: Dictionary = {}
	for a in e2.herd:
		if bool(a.get("prime", false)):
			var mates := 0
			for b in e2.herd:
				if int(b.g) == int(a.g) and not bool(b.weak) and int(b.id) != int(a.id) and (b.p as Vector2).distance_to(a.p) < 700.0:
					mates += 1
			if mates >= 2 and e2.terrain.water_at(a.p) < 0.01:
				lead = a
				break
	check(not lead.is_empty(), "a leader with healthy herd-mates near")
	if not lead.is_empty():
		e2.pack.clear()
		lead.stam = 0.0
		e2.hero.p = (lead.p as Vector2) + Vector2(60, 0)
		e2.hero.hp = e2.hero.max_hp
		var all: Array = []
		var broke := false
		for i in 400:
			lead.stam = 0.0
			lead.kick_t = 5.0            # its own kick is not what is tested
			var got: Array = names(e2.step(DT, {"bite": true}))
			all.append_array(got)
			if "kick" in got:
				broke = e2.hold_id == -1
				break
		check("charge_warn" in all and "tele" in all and "charge" in all, "holding the leader: a herd-mate warns and charges")
		check(broke and e2.hero.hp < e2.hero.max_hp, "a wolf that keeps holding is hit and loses its hold")
		check(float(lead.prog) > 0.0, "what was won of the hold stays on the animal (%.2f)" % float(lead.prog))
		# the reward
		var e3 = world(4)
		var plain: Dictionary = {}
		var lead3: Dictionary = {}
		for a in e3.herd:
			if bool(a.get("prime", false)) and lead3.is_empty():
				lead3 = a
		for a in e3.herd:
			if not lead3.is_empty() and int(a.g) == int(lead3.g) and not bool(a.get("prime", false)) and not bool(a.weak):
				plain = a
				break
		var xp0: int = e3.xp
		var ev3: Array = []
		e3._kill(plain, ev3)
		var gain_plain: int = e3.xp - xp0
		xp0 = e3.xp
		e3._kill(lead3, ev3)
		check(e3.xp - xp0 == gain_plain * 2 and e3.primes == 1 and "prime" in names(ev3), "the leader is worth twice the experience (%d against %d)" % [e3.xp - xp0, gain_plain])
		if e3.life != null:
			var meats: Array = []
			for ci in e3.life.kills:
				if str(e3.carcasses[ci].by) == "you":
					meats.append(float(e3.carcasses[ci].meat))
			meats.sort()
			check(meats.size() == 2 and float(meats[1]) == 2.0 * float(meats[0]), "and leaves twice the meat (%s)" % str(meats))
	# --- a wolf alone at the first rank against a leader (2026-12-23): its kick takes back at most half of what the
	# hold just won, so every hold leaves something (the flat 0.2 made a leader impossible to bring down alone)
	var e4 = world(1)
	var lead4: Dictionary = {}
	for a in e4.herd:
		if bool(a.get("prime", false)) and e4.terrain.water_at(a.p) < 0.01 and lead4.is_empty():
			lead4 = a
	check(not lead4.is_empty(), "a leader at the first rank")
	if not lead4.is_empty():
		e4.pack.clear()
		var kicks := 0
		var kept := true
		for i in 3000:
			if not bool(lead4.alive) or kicks >= 3:
				break
			e4._def_t = 99.0             # no herd-mate charges: only the leader's own kick is tested
			lead4.stam = 0.0
			e4.hero.hp = e4.hero.max_hp
			if e4.hold_id == -1:
				e4.hero.p = (lead4.p as Vector2) + Vector2(40, 0)
			var before: float = float(lead4.prog)
			var won: float = float(lead4.get("gain", 0.0))
			var got4: Array = names(e4.step(DT, {"bite": true}))
			if "kick" in got4 and won > 0.0:
				kicks += 1
				kept = kept and float(lead4.prog) >= before - won * 0.5 - 0.02 and float(lead4.prog) > 0.0
		check(kicks >= 1 and kept, "the leader's kick leaves at least half of what the hold won (%d kicks, %.2f kept)" % [kicks, float(lead4.prog)])
		check(absf(e4.CHARGE_REST - 6.0) < 0.01, "the herd rests 6 s after a charge")
	print("%d failed (%.1f s)" % [fails, float(Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if fails > 0 else 0)

func world_tele(rank: int) -> float:
	var e = world(rank)
	return e._tele_time(false)

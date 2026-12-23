extends SceneTree

## Archery Clash 2D rules + balance, headless. Use a throwaway APPDATA: the purse check writes the progress file.
## godot --headless --path . --script res://tools/test_sky_archers.gd -- rules | survival [diff 0-2] | campaign [new|ok|good] [from] [to]   (under a minute each; two at a time)
## Bots of three skills play every campaign level and Survival; prints win rates and checks the rules.

const Eng = preload("res://scripts/games/sky_archers/sky_archers_engine.gd")
const Prog = preload("res://scripts/games/sky_archers/sky_archers_progress.gd")
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

## Pull that lands on `to` (search over the pull angle at a strong pull), off by err degrees.
func aim(e, to: Vector2, err: float) -> Vector2:
	var speed: float = 350.0 + 5.8 * 165.0
	var from: Vector2 = e.muzzle()
	var dx := to.x - from.x
	var h := from.y - to.y
	var a: float = Eng.G * dx * dx / (2.0 * speed * speed)
	var disc := dx * dx - 4.0 * a * (h + a)
	var ang := atan((dx - sqrt(maxf(0.0, disc))) / (2.0 * a)) + deg_to_rad(e.rng.randfn(0.0, err))
	return Vector2(cos(ang), -sin(ang)) * 165.0

## skill = [aim error in degrees, seconds between shots]
func play(e, skill: Array, limit: float = 400.0) -> void:
	var cd := 1.5
	var t := 0.0
	while not e.over and not e.won and t < limit:
		if e.supply:
			for item in ["repair", "shield", "triple"]:
				e.buy(item)
			e.next_wave()
		e.step(1.0 / 30.0)
		e.events.clear()
		t += 1.0 / 30.0
		cd -= 1.0 / 30.0
		if cd <= 0.0:
			for en in e.enemies:
				if en.hp > 0:
					e.fire_player(aim(e, en.pos + Vector2(0, -80), float(skill[0])), 0)
					cd = float(skill[1])
					break

func _initialize() -> void:
	var skills := {"new": [4.5, 2.2], "ok": [2.8, 1.8], "good": [1.6, 1.4]}
	var t0 := Time.get_ticks_msec()
	var part: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "rules"
	var a := OS.get_cmdline_user_args()
	# survival, bare gear
	for d in (3 if part == "survival" else 0):
		if a.size() > 1 and int(a[1]) != d:
			continue
		for sk in skills:
			var ks := []
			var wins := 0
			for i in 15:
				var e = Eng.new()
				e.rng.seed = i * 7 + d
				e.reset(d)
				play(e, skills[sk])
				ks.append(e.kills)
				wins += int(e.won)
			ks.sort()
			print("survival diff %d %-4s kills median %d (low %d, high %d) wins %d/15" % [d, sk, ks[7], ks[1], ks[13], wins])
	# campaign, gear bought as a player would by then (one line level per 2.5 levels)
	for sk in (skills if part == "campaign" else {}):
		if a.size() > 1 and a[1] != sk:
			continue
		var line := ""
		for n in range(int(a[2]) if a.size() > 2 else 1, (int(a[3]) if a.size() > 3 else Eng.LEVELS.size()) + 1):
			var wins := 0
			for i in 10:
				var e = Eng.new()
				e.rng.seed = i * 13 + n
				var g := int(n / 2.5)
				for k in g:
					e.gear[Eng.GEAR[k % 4]] += 1
				e.reset_level(n, 1)
				play(e, skills[sk])
				wins += int(e.won)
			line += " %d:%d%%" % [n, wins * 10]
		print("campaign normal %-4s%s" % [sk, line])
	if part == "rules":
		rules(skills)
	print("OK" if bad == 0 else "%d FAILED" % bad, "  (%.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(1 if bad else 0)

func rules(skills: Dictionary) -> void:
	var e = Eng.new()
	e.gear.armor = 1
	e.reset(1)
	for p in e.PIECES:
		ok(int(e.armor[p]) == 2, "bronze takes 2")
	e._hit_player({"stuck": 0.0}, "head")
	ok(e.hp == e.max_hp() and e.events[-1] == "crack:helmet", "helmet cracks, no damage")
	e._hit_player({"stuck": 0.0}, "head")
	ok(e.events[-1] == "break:helmet", "helmet breaks off")
	e._hit_player({"stuck": 0.0}, "head")
	ok(e.hp == e.max_hp() - 28.0, "bare head hurts")
	e.coins = 1000
	ok(e.buy("repair") and e.armor_whole() and not e.buy("repair"), "repair once")
	ok(e.buy("shield") and not e.buy("shield"), "shield caps at 3")
	# save / resume keeps the wave and who is left
	for seed_ in 24:
		e = Eng.new()
		e.rng.seed = seed_
		if seed_ % 2 == 0:
			e.reset_level(1 + seed_ % 20, 1)
		else:
			e.reset(1)
		play(e, skills.ok, float(seed_) * 2.5)
		if e.over or e.won:
			continue
		var d = JSON.parse_string(JSON.stringify(e.to_dict()))
		var f = Eng.new()
		ok(f.from_dict(d), "resume")
		ok(f.wave() == e.wave() and f.mode == e.mode and f.level == e.level and f.coins == e.coins, "same place")
		ok(e.break_t > 0.0 or f.wave_left() == e.wave_left(), "same archers left %d / %d" % [f.wave_left(), e.wave_left()])
		play(f, [0.4, 0.8], 600.0)
		ok(f.over or f.won, "resumed run ends")
	# a run saved by pack v8
	e = Eng.new()
	ok(e.from_dict({"v": 1, "difficulty": 1, "hp": 60.0, "kills": 12, "coins": 300, "helmet": true}) and e.wave() == 3, "old save")
	# every level can be finished, waves never stall
	for n in range(1, 21):
		e = Eng.new()
		e.rng.seed = n
		e.reset_level(n, 2)
		e.hp = 99999.0
		play(e, [0.5, 0.8], 600.0)
		ok(e.won and e.kills == e.level_archers(), "level %d finishes" % n)
	# endless goes on after the win
	e = Eng.new()
	e.reset(1)
	e.hp = 99999.0
	play(e, [0.4, 0.8], 900.0)
	ok(e.won, "survival can be won")
	e.continue_endless()
	play(e, [0.4, 0.8], 60.0)
	ok(e.wave() > 10 and not e.won, "endless goes on")
	# purse
	var p = Prog.new()
	p.data = Prog.clean({"earned": 2100})
	ok(p.buy("armor") and p.coins() == 1500 and p.buy("bow") and p.coins() == 900 and not p.buy("bow"), "purse")
	ok(p.win_level(1, 2) == 300 and p.win_level(1, 1) == 0 and p.win_level(1, 3) == 150 and p.furthest() == 2, "stars pay once")
	var m: Dictionary = Prog.merge(p.data, {"earned": 9000, "stars": {"2": 1}, "gear": {"arm": 1}})
	ok(int(m.earned) == 9000 and m.stars.size() == 2 and int(m.gear.armor) == 1 and int(m.gear.arm) == 1, "merge")
	ok(Prog.merge(m, m) == m, "merge is stable")
	# subscriber: gear 25% off in coins; the purse stays right when the subscription ends, and after a merge
	var sub := Prog.new()
	sub.data = Prog.clean({"earned": 2000})
	sub.sub_check = func(): return true
	ok(sub.price("armor") == 450 and sub.buy("armor") and sub.coins() == 1550, "subscriber price")
	ok(sub.price("armor") == 1050 and sub.buy("armor") and sub.coins() == 500, "subscriber price, level 2")
	sub.sub_check = Callable()
	ok(sub.coins() == 500 and sub.price("armor") == 2800 and sub.price("bow") == 600, "subscription over: gear and purse kept, list price again")
	ok(sub.gear("armor") == 2 and Prog.clean(JSON.parse_string(JSON.stringify(sub.data))) == sub.data, "saved and read back")
	var sm: Dictionary = Prog.merge(sub.data, {"earned": 2000})
	ok(sm == Prog.merge({"earned": 2000}, sub.data) and int(sm.cut.armor) == 3, "merge keeps the prices paid")
	# Continue: only after a defeat, half health, no arrow in the air
	e = Eng.new()
	e.reset(1)
	ok(not e.revive(), "no Continue while standing")
	play(e, [40.0, 9.0], 900.0)
	ok(e.over, "a bad archer falls")
	var k0: int = e.kills
	ok(e.revive() and not e.over and e.hp == e.max_hp() * 0.5 and e.arrows.is_empty() and e.kills == k0, "Continue")
	play(e, [1.0, 1.0], 20.0)
	ok(e.kills >= k0, "the run goes on")

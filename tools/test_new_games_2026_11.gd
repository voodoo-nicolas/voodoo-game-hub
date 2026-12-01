extends SceneTree

## Engine checks for the games added 2026-11-30 (Maze Paint, Knot Untie, Ball Run,
## Tower Drop, Bouncy Ball, Paint by Numbers, Guess the Person, Water Flow, Tank Clash).
##   godot --headless --path . --script res://tools/test_new_games_2026_11.gd
## Pure engines only: touches no saves.

var fails := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)

func _init() -> void:
	_maze_paint()
	_knot_untie()
	_ball_run()
	_tower_drop()
	_bouncy_ball()
	_paint_numbers()
	_guess_person()
	_water_flow()
	_tank_clash()
	_word_wheel()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)

func _maze_paint() -> void:
	var E = load("res://scripts/games/maze_paint/maze_paint_engine.gd")
	var e = E.new()
	for lv in range(1, E.MAX_LEVEL + 1):
		e.load_level(lv)
		_check(e.par >= 3, "maze_paint %d par %d" % [lv, e.par])
		# The stored route must paint everything.
		e.reset_paint()
		for d in e.solution:
			e.roll(d)
		_check(e.all_painted(), "maze_paint %d route paints all" % lv)
		_check(e.moves == e.par and e.stars() == 3, "maze_paint %d stars at par" % lv)
		_check(e.undo() and e.moves == e.par - 1, "maze_paint %d undo" % lv)
	var d: Dictionary = e.to_dict()
	var e2 = E.new()
	e2.from_dict(JSON.parse_string(JSON.stringify(d)))
	_check(e2.painted_count() == e.painted_count() and e2.par == e.par, "maze_paint save round trip")
	print("maze_paint ok")

func _knot_untie() -> void:
	var E = load("res://scripts/games/knot_untie/knot_untie_engine.gd")
	var e = E.new()
	for lv in range(1, E.MAX_LEVEL + 1):
		e.load_level(lv)
		_check(e.total_crossings() > 0, "knot_untie %d starts tangled" % lv)
		_check(e.par >= 1, "knot_untie %d par" % lv)
		var pegs := {}
		for r in e.ropes:
			for k in 2:
				_check(not pegs.has(r[k]), "knot_untie %d one end per peg" % lv)
				pegs[r[k]] = true
	# A crossing pair is detected and a parallel pair isn't.
	e.cols = 3
	e.rows = 3
	e.ropes = [[0, 8], [2, 6]]
	_check(e.total_crossings() == 1, "knot_untie X crosses")
	e.ropes = [[0, 2], [6, 8]]
	_check(e.solved(), "knot_untie parallel is solved")
	e.ropes = [[0, 2], [1, 7]]
	_check(not e.solved(), "knot_untie rope over a peg end clashes")
	print("knot_untie ok")

func _ball_run() -> void:
	var E = load("res://scripts/games/ball_run/ball_run_engine.gd")
	var e = E.new()
	for seed in 20:
		e.reset(seed + 1, seed % 3)
		var t := 0
		while not e.over and t < 6000:
			# A simple bot: dodge blocks ahead, jump gaps, take the orb's colour.
			for o in e.objects:
				if o.k == "gap" and o.z > 0.0 and o.z < e.speed * 0.12:
					e.jump()
			var best_x: float = e.x
			var best_s := -INF
			for k in 21:
				var x := -0.88 + k * 0.088
				var s := -absf(x - e.x) * 0.2
				for o in e.objects:
					if o.k == "block" and o.z > -0.5 and o.z < 12.0 and absf(o.x - x) < o.w * 0.5 + 0.2:
						s -= 10.0 * (13.0 - o.z)
					if o.k == "orb" and o.z > 0.0 and o.z < 10.0 and absf(o.x - x) < 0.15:
						s += 3.0
				if s > best_s:
					best_s = s
					best_x = x
			e.steer(move_toward(e.x, best_x, 0.06))
			e.step(1.0 / 60.0)
			t += 1
		_check(e.dist > 50.0, "ball_run bot rolls a bit (%d m, %s)" % [int(e.dist), e.why])
		for o in e.objects:
			pass
	# Every row of blocks leaves a lane.
	e.reset(99, 2)
	e.dist = 2000.0
	for i in 400:
		e._spawn_row()
	var zs := {}
	for o in e.objects:
		if o.k == "block":
			zs[snappedf(o.z, 0.01)] = true
	for z in zs:
		_check(e._widest_free(z) >= 0.5, "ball_run lane at z %s" % z)
	print("ball_run ok")

func _tower_drop() -> void:
	var E = load("res://scripts/games/tower_drop/tower_drop_engine.gd")
	var e = E.new()
	var best := 0
	for seed in 20:
		e.reset(seed + 1, 1)
		var t := 0
		while not e.over and t < 20000:
			e.step(1.0 / 60.0)
			if e.surface() == "gap":
				e.slam()
			t += 1
		best = maxi(best, e.depth)
		_check(e.depth > 20, "tower_drop perfect tapper goes deep (%d)" % e.depth)
	_check(e.hearts == 3, "tower_drop the bot never hit spikes")
	print("tower_drop ok, best ", best)

func _bouncy_ball() -> void:
	var E = load("res://scripts/games/bouncy_ball/bouncy_ball_engine.gd")
	var e = E.new()
	for seed in 10:
		e.reset(seed + 1, seed % 3)
		var t := 0
		while not e.over and t < 6000:
			# Steer to the highest pad the ball can still land on (below its apex; prefer its colour).
			var apex: float = e.y + maxf(0.0, e.vy) * maxf(0.0, e.vy) / (2.0 * E.GRAVITY)
			var target: float = e.x
			var bd := -INF
			for p in e.pads:
				if p.y < apex - 0.03 and p.y > e.floor_y - 0.01:
					var sc: float = p.y + (0.08 if int(p.col) == e.color else 0.0)
					if e.vy < 0.0 and p.y > e.y:
						continue
					if sc > bd:
						bd = sc
						target = p.x
			e.steer(move_toward(e.x, target, 0.025))
			e.step(1.0 / 60.0)
			t += 1
		_check(e.best_y > 3.0, "bouncy_ball bot climbs (%.1f)" % e.best_y)
	print("bouncy_ball ok")

func _paint_numbers() -> void:
	var E = load("res://scripts/games/paint_numbers/paint_numbers_engine.gd")
	var P = load("res://scripts/games/paint_numbers/paint_numbers_pictures.gd")
	var e = E.new()
	for i in P.count():
		e.load_picture(i)
		_check(e.w > 0 and e.h > 0 and e.colors.size() >= 2, "paint_numbers %d loads" % i)
		var rows: Array = P.PICTURES[i].rows
		for r in rows:
			_check(str(r).length() == e.w, "paint_numbers %s row width" % e.name())
			for ch in str(r):
				_check(P.PICTURES[i].pal.has(ch), "paint_numbers %s colour %s" % [e.name(), ch])
		_check(e.paint(0, 0, 99) == "wrong" and e.mistakes == 1, "paint_numbers wrong paint")
		for n in range(1, e.colors.size() + 1):
			e.fill_all(n)
		_check(e.done() and e.stars() == 2, "paint_numbers %d done" % i)
	print("paint_numbers ok")

func _guess_person() -> void:
	var E = load("res://scripts/games/guess_person/guess_person_engine.gd")
	var e = E.new()
	var wins := [0, 0]
	for seed in 300:
		e.new_game(seed + 1, seed % 3)
		_check(e.people.size() == 24, "guess_person 24 people")
		var turns := 0
		while e.winner == "" and turns < 40:
			# The player: ask the most even question, guess when one is left.
			if e.left(e.my_up) == 1:
				e.guess(e.my_up.find(true))
				break
			var best := -1
			var bd := INF
			for q in E.QUESTIONS.size():
				if e.asked.has(q):
					continue
				var y := 0
				var n := 0
				for i in e.people.size():
					if e.my_up[i]:
						n += 1
						if e.matches(i, q):
							y += 1
				if y == 0 or y == n:
					continue
				if absf(y - n / 2.0) < bd:
					bd = absf(y - n / 2.0)
					best = q
			_check(best >= 0, "guess_person always a useful question")
			if best < 0:
				break
			e.ask(best)
			_check(e.my_up[e.cpu_secret], "guess_person answers never hide the secret")
			var r: Dictionary = e.cpu_turn()
			if r.kind == "ask":
				_check(e.cpu_up[e.my_secret], "guess_person CPU keeps the true face")
			turns += 1
		_check(e.winner != "", "guess_person ends")
		wins[0 if e.winner == "me" else 1] += 1
	print("guess_person ok, best-question player vs CPU: ", wins)

func _water_flow() -> void:
	var E = load("res://scripts/games/water_flow/water_flow_engine.gd")
	var e = E.new()
	# Level 1 with a ramp from under the tap to the glass must win.
	e.load_level(0)
	var s: Dictionary = e.spec()
	var g: Array = s.glass
	var a := Vector2(float(s.tap[0]) - 30.0, float(s.tap[1]) + 80.0)
	var b := Vector2(float(g[0]) - float(g[2]) * 0.3, float(g[1]) - float(g[3]) - 10.0)
	_check(e.add_line(PackedVector2Array([a, b])) > 0.0, "water_flow draws")
	e.pour()
	var t := 0
	while not e.finished and t < 1200:
		e.step(1.0 / 60.0)
		t += 1
	_check(e.finished, "water_flow pour ends")
	_check(e.won, "water_flow level 1 ramp fills the glass (%d in glass)" % e.count_in_glass())
	for i in E.LEVELS.size():
		e.load_level(i)
		var gl: Array = e.spec().glass
		_check(float(e.spec().need) > 0.0 and float(gl[2]) >= 80.0, "water_flow level %d spec" % i)
	print("water_flow ok")

func _tank_clash() -> void:
	# 3D rebuild: the CPU (Expert) lands most shots; Easy lands far fewer; a fight
	# between two CPUs always ends; save round trip.
	var E = load("res://scripts/games/tank_clash/tank_clash_engine.gd")
	var e = E.new()
	var rates := []
	for lv in [0, 3]:
		var hits := 0
		for seed in 20:
			e.reset(seed + 1)
			e.turn = 1
			e.shots = 6
			var a = e.cpu_aim(1, lv)
			var r = e.predict(1, a.yaw, a.pitch, a.weapon)
			if r.f == 0 or not (r.get("splash", []) as Array).is_empty():
				hits += 1
		rates.append(hits)
	_check(rates[1] >= 16, "tank_clash Expert lands shots (%d/20)" % rates[1])
	_check(rates[0] < rates[1], "tank_clash Easy misses more than Expert (%s)" % str(rates))
	e.reset(77)
	var n := 0
	while not e.is_over() and n < 80:
		var a2 = e.cpu_aim(e.turn, 2)
		e.pick_weapon(e.turn, a2.weapon)
		e.set_aim(e.turn, a2.yaw, a2.pitch)
		e.fire()
		var k := 0
		while not e.shot.is_empty() and k < 5000:
			e.step(1.0 / 60.0)
			k += 1
		e.settle()
		n += 1
	_check(e.is_over(), "tank_clash CPU vs CPU ends (%d shots)" % n)
	var d: Dictionary = e.to_dict()
	var e2 = E.new()
	_check(e2.from_dict(JSON.parse_string(JSON.stringify(d))) and e2.tanks[0].hp == e.tanks[0].hp, "tank_clash save round trip")
	# Shop (2026-11-30): extra shells, hull, flares, paint survive a save; a flare decoys a
	# direct hit; online: two engines fed the same state and shot stay identical.
	var e3 = E.new()
	e3.reset(5, {"hp": [160, 120], "extra": [[2, 1], [0, 0]], "flares": [2, 0], "paint": [6, 1], "armor": [30, 0], "pow": [140, 100]})
	_check(e3.tanks[0].ammo == [-1, 4, 4, 0] and int(e3.tanks[0].max) == 160 and int(e3.tanks[0].paint) == 6, "tank_clash shop loadout")
	var e4 = E.new()
	e4.from_dict(JSON.parse_string(JSON.stringify(e3.to_dict())))
	_check(int(e4.tanks[0].flares) == 2 and int(e4.tanks[0].paint) == 6 and int(e4.tanks[0].max) == 160, "tank_clash shop fields round trip")
	# Cluster Bomb + UAV (2026-12-01): one cluster per fight, 3 + rank bomblets; drone hits 5 + rank.
	var ec = E.new()
	ec.reset(7, {"cluster": [3, 0], "uav": [4, 0], "graffiti": [2, 0], "flag": [5, 0]})
	_check(ec.tanks[0].ammo[3] == 1 and ec.tanks[1].ammo[3] == 0 and int(ec.tanks[0].drones) == 2, "tank_clash cluster / drone loadout")
	ec.wind = Vector2.ZERO
	var ac = ec.cpu_plan(0, 3)
	ac.weapon = 3   # aim the cluster bomb itself
	while not ec.cpu_think(ac):
		pass
	ec.pick_weapon(0, 3)
	ec.set_aim(0, ac.yaw, ac.pitch)
	var hp_before: int = int(ec.tanks[1].hp)
	ec.fire()
	var cres: Array = []
	while not ec.shot.is_empty():
		cres += ec.step(1.0 / 60.0)
	_check(cres.size() == 1 and (cres[0].get("bomblets", []) as Array).size() == 6, "tank_clash cluster scatters 3 + rank bomblets")
	_check(int(ec.tanks[1].hp) < hp_before and ec.tanks[0].ammo[3] == 0, "tank_clash cluster bomb hurts, once per fight")
	_check(ec.arm_uav(0) and not ec.arm_uav(0), "tank_clash drone arms once per shot")
	var hp2: int = int(ec.tanks[1].hp)
	var dd: int = ec.drone_strike()
	_check(dd == 9 and int(ec.tanks[1].hp) == maxi(0, hp2 - 9) and ec.drone_strike() == 0, "tank_clash drone strikes for 5 + rank")
	var ed = E.new()
	ed.from_dict(JSON.parse_string(JSON.stringify(ec.to_dict())))
	_check(int(ed.tanks[0].drones) == 1 and int(ed.tanks[0].graffiti) == 2 and int(ed.tanks[0].flag) == 5 and int(ed.tanks[0].cluster) == 3, "tank_clash cluster / drone / looks round trip")
	_check(e3.arm_flare(0) and not e3.arm_flare(0) and int(e3.tanks[0].flares) == 1, "tank_clash flare arms once per turn")
	e3.fire()
	while not e3.shot.is_empty():
		e3.step(1.0 / 60.0)
	e3.settle()
	_check(e3.turn == 1 and int(e3.tanks[0].flare_up) == 1, "tank_clash flare stays up for the enemy's shot")
	var hit_found := false
	for seed2 in 30:
		var ex = E.new()
		ex.reset(seed2 + 100, {"flares": [1, 0]})
		ex.arm_flare(0)
		ex.turn = 1
		ex.wind = Vector2.ZERO
		var a3 = ex.cpu_aim(1, 3)
		var pr = ex.predict(1, a3.yaw, a3.pitch, a3.weapon)
		if pr.f != 0:
			continue
		hit_found = true
		ex.pick_weapon(1, a3.weapon)
		ex.set_aim(1, a3.yaw, a3.pitch)
		ex.fire()
		var res: Array = []
		while not ex.shot.is_empty():
			res.append_array(ex.step(1.0 / 60.0))
		_check(str(res[0].kind) == "flare" and int(ex.tanks[0].hp) == E.MAX_HP and int(ex.tanks[0].flare_up) == 0, "tank_clash flare decoys a direct hit (%s)" % str(res[0].kind))
		break
	_check(hit_found, "tank_clash found a direct hit to decoy")
	var host = E.new()
	host.reset(42, {"flares": [1, 1], "paint": [3, 4]})
	var guest = E.new()
	guest.from_dict(JSON.parse_string(JSON.stringify(host.to_dict())))
	for shot_n in 6:
		var aim = host.cpu_aim(host.turn, 1)
		for eng in [host, guest]:
			eng.pick_weapon(eng.turn, aim.weapon)
			eng.set_aim(eng.turn, aim.yaw, aim.pitch)
			if shot_n == 1:
				eng.arm_flare(eng.turn)
			eng.fire()
			while not eng.shot.is_empty():
				eng.step(1.0 / 30.0 if eng == host else 1.0 / 144.0)
			eng.settle()
		if host.is_over():
			break
	_check(JSON.stringify(host.to_dict()) == JSON.stringify(guest.to_dict()), "tank_clash online: both phones agree after 6 shots")
	print("tank_clash ok: Easy %d/20, Expert %d/20, CPU duel %d shots" % [rates[0], rates[1], n])

## Word Wheel (added later the same day): every level's crossword is consistent,
## every word can be spelt from the wheel, and finding all words finishes it.
func _word_wheel() -> void:
	var E = load("res://scripts/games/word_wheel/word_wheel_engine.gd")
	var e = E.new()
	for lang in ["en", "es"]:
		_check(E.count(lang) >= 100, "word_wheel %s level count" % lang)
		for i in E.count(lang):
			e.load_level(lang, i)
			_check(e.words.size() >= 4, "word_wheel %s %d words" % [lang, i])
			var seen := {}
			for wd in e.words:
				var word: String = wd[0]
				var pool: String = e.letters
				for ch in word:
					var k := pool.find(ch)
					_check(k >= 0, "word_wheel %s %d %s from wheel" % [lang, i, word])
					if k >= 0:
						pool = pool.substr(0, k) + pool.substr(k + 1)
				for k in word.length():
					var c := Vector2i(int(wd[1]) + (k if int(wd[3]) == 0 else 0), int(wd[2]) + (k if int(wd[3]) == 1 else 0))
					_check(not seen.has(c) or seen[c] == word[k], "word_wheel %s %d crossing %s" % [lang, i, word])
					seen[c] = word[k]
			for wd in e.words:
				_check(e.try_word(wd[0]) == "found", "word_wheel %s %d find" % [lang, i])
			_check(e.done(), "word_wheel %s %d done" % [lang, i])
	e.load_level("en", 5)
	_check(e.hint() and e.revealed.size() == 1, "word_wheel hint")
	print("word_wheel ok")

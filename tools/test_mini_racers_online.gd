extends SceneTree

## Mini Racers online, whole screens, without the network: three copies of the game at one table
## through the fake Realtime server of tools/test_online_table.gd (host, join by code, Start, a
## few seconds of racing, everyone over the line, the host's NEXT RACE).
##   godot --headless --path . --script res://tools/test_mini_racers_online.gd
## WRITES the real Mini Racers stats and prefs: back up
## %APPDATA%\Godot\app_userdata\Voodoo first (CLAUDE.md), restore after.

const T = preload("res://tools/test_online_table.gd")
const GAME := "res://scenes/games/mini_racers/mini_racers.tscn"

var fails := 0
var server

func _initialize() -> void:
	_run()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait(sec: float) -> void:
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame

## Waits in race time, not on the wall clock: a busy PC runs the race slower (at most a minute).
func _race(g, t: float) -> void:
	var until := Time.get_ticks_msec() + 60000
	while g.engine.t < t and Time.get_ticks_msec() < until:
		await process_frame

## A one-way course with the cat behind the field: every phone runs it, sees the same cat, and the same cars are eaten.
func _cat_chase(games: Array) -> void:
	games[0].prefs.rule = "cat"
	games[0]._net_new_race(20)
	await _frames(12)
	for g in games:
		ok(g.track_i == 20 and g.engine.rule == "cat" and g.engine.hunter != null, "every phone runs the Cat Chase (%d, %s)" % [g.track_i, g.engine.rule])
		g.review_auto_mine()
	Engine.time_scale = 4.0
	var until := Time.get_ticks_msec() + 85000
	var worst := 0.0
	while Time.get_ticks_msec() < until and not (games[0].engine.done and games[1].engine.done and games[2].engine.done):
		await process_frame
		if games[0].engine.t > 6.0 and not games[0].engine.done:
			for i in [1, 2]:
				worst = maxf(worst, absf(float(games[i].engine.hunter.s) - float(games[0].engine.hunter.s)) * float(games[0].engine.track.step))
	Engine.time_scale = 1.0
	var out: Array = games.map(func(g): return g.engine.karts.filter(func(k): return k.out).map(func(k): return k.id))
	print("cat chase online: eaten %s, the cats at most %.0f m apart" % [str(out), worst])
	for i in 3:
		ok(games[i].engine.done, "Cat Chase: phone %d reached the end" % i)
		ok(out[i] == out[0], "Cat Chase: the same cars are eaten (%s)" % str(out))
	ok(games[0].engine.results() == games[1].engine.results() and games[0].engine.results() == games[2].engine.results(), "Cat Chase: the same order everywhere (%s / %s / %s)" % [games[0].engine.results(), games[1].engine.results(), games[2].engine.results()])

func _run() -> void:
	OS.set_environment("HUB_DEMO", "0")   # the full game: a demo player may not host or join
	server = T.FakeServer.new()
	root.add_child(server)
	T.FakeRoom.server = server
	var games: Array = []
	for i in 3:
		var g: Node = load(GAME).instantiate()
		root.add_child(g)
		games.append(g)
	await _frames(4)
	for g in games:
		if g.info:
			g.info.close()
		g.prefs.auto_gas = true
		ok(g.tbl != null, "the game has the online table on this app")
		g.tbl.lobby.room_script = T.FakeRoom
	var host: Node = games[0]
	# the Garage: coins buy a vehicle once, the paint is the player's own
	games[1].prefs.coins = 700
	games[1].prefs.owned = ["stripe"]
	ok(not games[1].buy("car", "scout") and not games[1].owns("car", "scout"), "a car that costs more than the coins is not sold")
	ok(games[1].buy("car", "buggy") and games[1].owns("car", "buggy") and games[1].coins() == 100 and str(games[1].prefs.car) == "buggy", "700 coins buy the 600-coin buggy, 100 left (%d)" % games[1].coins())
	ok(not games[1].buy("car", "buggy") and games[1].coins() == 100, "a car is bought once")
	games[1].choose("color", "p7")
	games[1].prefs.owned_racer = ["moss"]
	games[1].prefs.owned_trail = ["bubbles"]
	games[1].choose("racer", "moss")
	games[1].choose("trail", "bubbles")
	host.prefs.rule = "race"
	host.prefs.speed = 2
	host.online_host(3)
	await _frames(6)
	var code: String = str(host.tbl.lobby.room.code)
	ok(code.length() == 5, "the host's lobby has a code (%s)" % code)
	ok(not host.home.is_home_visible(), "Home is hidden under the lobby")
	for k in [1, 2]:
		var lob = games[k].tbl.lobby
		games[k].online_join()
		lob._name_edit.text = "Guest %d" % k
		lob._code_edit.text = code
		lob._on_join()
		await _frames(8)
	ok(host.tbl.lobby.room.seats.size() == 3, "three people in the lobby")
	host.tbl.lobby._on_start()
	paused = false
	await _frames(12)
	var ids: Array = []
	for g in games:
		ok(g.mode == "online" and g.started and g.engine != null and g.engine.net, "every phone is in the online race")
		ok(g.track_i == 3 and int(g.engine.speed_class) == 2, "every phone has the host's track and speed class (%d, %d)" % [g.track_i, int(g.engine.speed_class) if g.engine else -1])
		ok(not g.home.is_home_visible(), "Home is hidden in the race")
		ids.append(g.my_id)
	ok(ids == [0, 1, 2], "seats drive karts 0, 1, 2 (got %s)" % str(ids))
	if fails > 0:
		print("MINI RACERS ONLINE TEST: FAIL (%d)" % fails)
		quit(1)
		return
	ok(not host.engine.kart(0).remote and host.engine.kart(1).remote and not host.engine.kart(5).remote, "the host drives its kart and the computer karts")
	ok(games[1].engine.kart(0).remote and not games[1].engine.kart(1).remote and games[1].engine.kart(5).remote, "a guest drives only its own kart")
	ok(games[1].kart_name(1) == games[1].tr("You") and host.kart_name(1) == "Guest 1", "names: You / the lobby name (host sees %s)" % host.kart_name(1))
	if "cat" in OS.get_cmdline_user_args():          # only the Cat Chase, to run beside the rest
		await _cat_chase(games)
		print("MINI RACERS ONLINE TEST (cat): %s (%d failure(s))" % ["PASS" if fails == 0 else "FAIL", fails])
		quit(1 if fails else 0)
		return
	var sent0: int = server.sent
	var since := Time.get_ticks_msec()
	var until_done := 0
	for g in games:
		await _race(g, 5.0)
	await _wait(maxf(0.0, 9.0 - (Time.get_ticks_msec() - since) / 1000.0))   # the countdown (3.6 s), then five seconds of racing
	var per_sec := float(server.sent - sent0) / ((Time.get_ticks_msec() - since) / 1000.0)
	print("online: %.1f messages a second sent by 3 phones" % per_sec)
	ok(per_sec < 25.0, "three phones send %.1f messages a second (5 each = 15)" % per_sec)
	for i in 3:
		var real = games[i].engine.kart(i)
		ok(real.prog > -1.0, "phone %d has left the grid (%.0f samples from the line)" % [i, real.prog])
		for j in 3:
			if j != i:
				var copy = games[j].engine.kart(i)
				ok(copy.pos.distance_to(real.pos) < 6.0, "kart %d on phone %d is %.1f m from the real one" % [i, j, copy.pos.distance_to(real.pos)])
	ok(games[2].engine.kart(4).prog > 5.0, "the host's computer karts race on a guest's phone")
	ok(str(host.world.look_of(1).car) == "buggy" and host.world.look_of(1).col == host.Cars.paint(7), "the host sees the guest's buggy in the guest's paint (%s)" % str(host.world.look_of(1)))
	ok(str(host.world.look_of(1).get("racer")) == "moss" and str(host.world.look_of(1).get("trail")) == "bubbles", "the host sees the guest's racer and trail (%s)" % str(host.world.look_of(1)))
	for id in [4, 5]:
		ok(str(games[2].world.look_of(id).car) == str(host.world.look_of(id).car), "the computer's car %d looks the same on every phone" % id)
	# the pause menu does not stop an online race
	var t0: float = games[1].engine.t
	games[1]._on_pause()
	await _race(games[1], t0 + 0.6)
	ok(games[1].engine.t > t0 + 0.4, "the race runs on under a guest's pause menu")
	games[1].home.resume_play()
	paused = false
	# everyone a step from the line
	for i in 3:
		var e = games[i].engine
		var k = e.kart(i)
		var at: int = int(e.track.finish) - 4
		var sp: Vector3 = e.track.pos[at]
		var right: Vector2 = e.track.right[at]
		k.pos = Vector2(sp.x, sp.z) + right * (i - 1) * 3.5
		k.a = (e.track.dir[at] as Vector2).angle()
		k.vel = Vector2.ZERO
		k.idx = at
		k.spin_t = 0.0
		k.flip_t = 0.0
		k.fall_t = 0.0
		k.prog = float((e.laps - 1) * int(e.track.n) + at)
	until_done = Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < until_done and not (games[0].result.visible and games[1].result.visible and games[2].result.visible):
		await process_frame
	await _wait(0.5)
	for i in 3:
		ok(games[i].engine.done and games[i].result.visible, "phone %d shows the result" % i)
		ok(games[i].engine.finish_count >= 3, "phone %d saw everyone finish" % i)
	ok(host.result.next_btn.visible and not games[1].result.next_btn.visible, "only the host has NEXT RACE")
	ok(host.engine.results().slice(0, 3) == games[2].engine.results().slice(0, 3), "host and guest agree on the podium (%s / %s)" % [str(host.engine.results()), str(games[2].engine.results())])
	host.on_next()
	await _frames(12)
	for g in games:
		ok(g.track_i == 4 and not g.result.visible and g.engine.t < 0.0, "NEXT RACE starts the next track on every phone (%d)" % g.track_i)
	# a Knockout race: the same karts are out on every phone, and it ends for everybody
	host.prefs.rule = "ko"
	host.on_next()
	await _frames(12)
	for g in games:
		ok(g.engine.rule == "ko", "every phone runs the Knockout")
	Engine.time_scale = 5.0
	var until := Time.get_ticks_msec() + 170000      # about 60 s on a free PC
	for g in games:
		g.review_auto_mine()
	while Time.get_ticks_msec() < until and not (games[0].engine.done and games[1].engine.done and games[2].engine.done):
		await process_frame
	Engine.time_scale = 1.0
	for i in 3:
		ok(games[i].engine.done, "Knockout: phone %d reached the end (%d still in)" % [i, games[i].engine.ko_alive()])
	# the order that counts is the one on the cards: the judge's word is on its way when a race has just ended
	until = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until and not (games[0].over_shown and games[1].over_shown and games[2].over_shown):
		await process_frame
	var cards := games.map(func(g): return g.result.lines.filter(func(l): return int(l.id) >= 0).map(func(l): return int(l.id)))
	ok(cards[0].size() == 6 and cards[0] == cards[1] and cards[0] == cards[2], "Knockout: the same order everywhere (%s / %s / %s)" % cards)
	ok(games.all(func(g): return g.engine.results() == cards[0]), "Knockout: every engine has the order of the cards (%s)" % str(games.map(func(g): return g.engine.results())))
	# the host's phone goes away in mid-race: the first guest drives the computer karts on
	host.prefs.rule = "race"
	host.on_next()
	await _frames(12)      # the new race has reached every phone
	ok(games[2].engine.t < 0.0, "a new race after the Knockout")
	await _race(games[2], 1.5)
	var before: float = games[2].engine.kart(4).prog
	server.drop(host) if server.has_method("drop") else null
	host.set_process(false)
	host.tbl.lobby.room.leave()
	await _wait(4.0)
	await _race(games[2], 7.5)
	ok(games[1]._adopted and not games[2]._adopted, "the first guest took over the computer karts (%s, %s)" % [games[1]._adopted, games[2]._adopted])
	ok(games[2].engine.kart(4).prog > before + 15.0, "the computer karts race on without the host (%.0f -> %.0f)" % [before, games[2].engine.kart(4).prog])
	print("MINI RACERS ONLINE TEST: %s (%d failure(s))" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)

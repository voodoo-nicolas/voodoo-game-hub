extends SceneTree

## Wave Kings online, whole screens, without the network: three copies of the game at one table
## through the fake Realtime server of tools/test_online_table.gd (host, join by code, Start, a
## few seconds of racing, everyone over the line, the host's NEXT RACE).
##   godot --headless --path . --script res://tools/test_wave_kings_online.gd
## WRITES the real Wave Kings stats and prefs: back up
## %APPDATA%\Godot\app_userdata\Voodoo first (CLAUDE.md), restore after.

const T = preload("res://tools/test_online_table.gd")
const GAME := "res://scenes/games/wave_kings/wave_kings.tscn"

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
	# what a guest wears shows on the others' phones
	games[1].prefs.owned_boat = ["bolt"]
	games[1].prefs.owned_rider = ["ninja"]
	games[1].prefs.owned_trail = ["bubbles"]
	games[1].prefs.owned_color = ["teal"]
	games[1].choose("boat", "bolt")
	games[1].choose("rider", "ninja")
	games[1].choose("trail", "bubbles")
	games[1].choose("color", "teal")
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
	ok(ids == [0, 1, 2], "seats drive boats 0, 1, 2 (got %s)" % str(ids))
	if fails > 0:
		print("WAVE KINGS ONLINE TEST: FAIL (%d)" % fails)
		quit(1)
		return
	ok(not host.engine.boat(0).remote and host.engine.boat(1).remote and not host.engine.boat(5).remote, "the host drives its boat and the computer boats")
	ok(games[1].engine.boat(0).remote and not games[1].engine.boat(1).remote and games[1].engine.boat(5).remote, "a guest drives only its own boat")
	ok(games[1].boat_name(1) == games[1].tr("You") and host.boat_name(1) == "Guest 1", "names: You / the lobby name (host sees %s)" % host.boat_name(1))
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
		var real = games[i].engine.boat(i)
		ok(real.prog > -1.0, "phone %d has left the grid (%.0f samples from the line)" % [i, real.prog])
		for j in 3:
			if j != i:
				var copy = games[j].engine.boat(i)
				ok(copy.pos.distance_to(real.pos) < 6.0, "boat %d on phone %d is %.1f m from the real one" % [i, j, copy.pos.distance_to(real.pos)])
	ok(games[2].engine.boat(4).prog > 5.0, "the host's computer boats race on a guest's phone")
	var look: Dictionary = host.world.look_of(1)
	ok(host.engine.boat(1).type == "hydro" and games[2].engine.boat(1).type == "hydro", "the guest's hull is a hydroplane on every phone")
	ok(host.engine.boats.slice(3).map(func(b): return b.type) == games[1].engine.boats.slice(3).map(func(b): return b.type), "the computer's boats have the same hulls everywhere")
	ok(str(look.boat) == "bolt" and str(look.rider) == "ninja" and str(look.trail) == "bubbles" and look.col == games[1].my_look().col, "the host sees the guest's boat, rider, trail and paint (%s)" % str(look))
	ok(str(games[2].world.look_of(5).boat)  in ["marlin", "skate", "wasp"], "the computer drives plain boats")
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
		var k = e.boat(i)
		var at: int = int(e.track.n) - 4
		var sp: Vector3 = e.track.pos[at]
		var right: Vector2 = e.track.right[at]
		k.pos = Vector2(sp.x, sp.z) + right * (i - 1) * 3.5
		k.a = (e.track.dir[at] as Vector2).angle()
		k.vel = Vector2.ZERO
		k.idx = at
		k.crash_t = 0.0
		k.air = false
		k.y = sp.y
		k.prog = float(e.laps * int(e.track.n) - 4)
		k.lap = e.laps - 1
		k.check = e.laps * (e.track.checks.size() + 1) - 1      # every checkpoint but the line itself
		k.laps_done = []
		for l in e.laps - 1:
			k.laps_done.append(50.0)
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
	# a Knockout race: the same boats are out on every phone, and it ends for everybody
	host.prefs.rule = "ko"
	host.on_next()
	await _frames(12)
	for g in games:
		ok(g.engine.rule == "ko", "every phone runs the Knockout")
	Engine.time_scale = 5.0
	var until := Time.get_ticks_msec() + 420000      # about 60 s on a free PC
	for g in games:
		g.review_auto_mine()
	while Time.get_ticks_msec() < until and not (games[0].engine.done and games[1].engine.done and games[2].engine.done):
		await process_frame
	Engine.time_scale = 1.0
	for i in 3:
		ok(games[i].engine.done, "Knockout: phone %d reached the end (%d still in)" % [i, 6 - games[i].engine.out_count])
	# the order that counts is the one on the cards: the judge's word is on its way when a race has just ended
	until = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until and not (games[0].over_shown and games[1].over_shown and games[2].over_shown):
		await process_frame
	var cards := games.map(func(g): return g.result.lines.filter(func(l): return int(l.id) >= 0).map(func(l): return int(l.id)))
	ok(cards[0].size() == 6 and cards[0] == cards[1] and cards[0] == cards[2], "Knockout: the same order everywhere (%s / %s / %s)" % cards)
	ok(games.all(func(g): return g.engine.results() == cards[0]), "Knockout: every engine has the order of the cards (%s)" % str(games.map(func(g): return g.engine.results())))
	# the host's phone goes away in mid-race: the first guest drives the computer boats on
	host.prefs.rule = "race"
	host.on_next()
	await _frames(12)      # the new race has reached every phone
	ok(games[2].engine.t < 0.0, "a new race after the Knockout")
	await _race(games[2], 1.5)
	var before: float = games[2].engine.boat(4).prog
	server.drop(host) if server.has_method("drop") else null
	host.set_process(false)
	host.tbl.lobby.room.leave()
	await _wait(4.0)
	await _race(games[2], 7.5)
	ok(games[1]._adopted and not games[2]._adopted, "the first guest took over the computer boats (%s, %s)" % [games[1]._adopted, games[2]._adopted])
	ok(games[2].engine.boat(4).prog > before + 15.0, "the computer boats race on without the host (%.0f -> %.0f)" % [before, games[2].engine.boat(4).prog])
	print("WAVE KINGS ONLINE TEST: %s (%d failure(s))" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)

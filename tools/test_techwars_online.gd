extends SceneTree

## TechWars online, whole scenes, without the network: three copies of the game at one table through the fake Realtime
## server of tools/test_online_table.gd (host, join by code, Start, shooting, going down, the end, NEXT BATTLE, the host
## leaves).    python tools/techwars_play.py <any folder> --test res://tools/test_techwars_online.gd --timeout 110

const T = preload("res://tools/test_online_table.gd")
const GAME := "res://scenes/games/techwars/techwars.tscn"

var fails := 0
var server

func _initialize() -> void:
	_run()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("ok    " if cond else "FAIL  ", what)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _until(f: Callable, sec: float) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		if f.call():
			return true
		await process_frame
	return f.call()

func _done() -> void:
	print("TECHWARS ONLINE TEST: %s (%d wrong)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)

func _run() -> void:
	OS.set_environment("HUB_DEMO", "0")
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
		g.progress.mem_only = true
		g.prefs.pic = 1
		g.progress.data = g.Progress.clean({})
		ok(g.tbl != null, "the game has the online table")
		g.tbl.lobby.room_script = T.FakeRoom
	var host: Node = games[0]
	games[1].progress.data.paid = {"p:cobalt": 300, "u:plate:1": 200, "u:plate:2": 400}
	games[1].progress.data.paint = "cobalt"
	# a fight that waits must survive an online evening
	host.SaveUtil.write(host.SAVE_PATH, {"v": 1, "fight": {"v": 1, "mission": 3}})
	host.online_host(1, true)
	await _frames(6)
	var code: String = str(host.tbl.lobby.room.code)
	ok(code.length() == 5, "a code: %s" % code)
	ok(not host.home.is_home_visible(), "the menus are away under the lobby")
	for k in [1, 2]:
		var lob = games[k].tbl.lobby
		games[k].online_join()
		lob._name_edit.text = "Guest %d" % k
		lob._code_edit.text = code
		lob._on_join()
		await _frames(8)
	ok(host.tbl.lobby.room.seats.size() == 3, "three in the lobby")
	host.tbl.lobby._on_start()
	paused = false
	var all_in := await _until(func(): return games.all(func(g): return g.phase == "fight"), 60.0)
	ok(all_in, "all three are in the battle: %s" % str(games.map(func(g): return g.phase)))
	if not all_in:
		_done()
		return
	ok(games.map(func(g): return g.my_seat) == [0, 1, 2], "seats 0, 1, 2")
	ok(games.all(func(g): return g.zone == 1 and g.engine.seed_used == host.engine.seed_used), "the same place and map")
	ok(games.all(func(g): return g.engine.hp_max == 140.0), "equal mechs: 140 armor for everyone")
	await _until(func(): return games.all(func(g): return g.engine.pilots.size() == 2), 10.0)
	ok(games.all(func(g): return g.engine.pilots.size() == 2), "everyone sees two others")
	ok(host.engine.pilots[1].robot.get("name", "") == "Guest 1", "with their names")
	ok(str(host.net_paint.get(1)) == "cobalt" and host._paint_of(1).id == "cobalt", "and their paint")
	# a hit goes over
	for g in games:
		g.engine.safe = 0.0
	await _until(func(): return not host.engine.pilots[1].safe, 5.0)
	var sum0: float = games[1].engine.hp + games[1].engine.shield
	host.engine._harm(host.engine.pilots[1].robot, "core", 100.0, Vector3.ZERO)
	await _until(func(): return games[1].engine.hp + games[1].engine.shield < sum0 - 20.0, 5.0)
	ok(absf(sum0 - 40.0 - games[1].engine.hp - games[1].engine.shield) < 8.0, "100 damage arrive as 40: %.0f -> %.0f" % [sum0, games[1].engine.hp + games[1].engine.shield])
	# the pause menu stops nobody
	var t0: float = games[2].engine.t
	games[2]._on_pause()
	await _until(func(): return games[2].engine.t > t0 + 0.5, 6.0)
	ok(games[2].engine.t > t0 + 0.4, "the battle goes on under the pause menu")
	games[2].home.resume_play()
	paused = false
	# down, counted everywhere, and up again
	host.engine._harm(host.engine.pilots[1].robot, "core", 900.0, Vector3.ZERO)
	await _until(func(): return games.all(func(g): return g.engine.kills_of(0) == 1), 6.0)
	ok(games.all(func(g): return g.engine.kills_of(0) == 1 and g.engine.downs_of(1) == 1), "a take-down counts on every phone")
	ok(games[1].engine.hp <= 0.0 and games[1].hud.feeds.size() == 1, "guest 1 is down and is told by whom")
	await _until(func(): return games[1].engine.hp > 0.0 and host.engine.pilots[1].robot != null, 12.0)
	ok(games[1].engine.hp == games[1].engine.hp_max and host.engine.pilots[1].robot != null, "and stands again, for the others too")
	# ten: the end on every phone
	for i in 4:
		games[1].engine.downs = [9, 0, 0, 0]
	await _until(func(): return host.engine.kills_of(0) >= 9, 5.0)
	games[1].engine.downs = [10, 0, 0, 0]
	await _until(func(): return games.all(func(g): return g.result.visible), 25.0)
	ok(games.all(func(g): return g.result.visible and g.engine.over), "the result card on every phone")
	ok(games.all(func(g): return g.engine.final == host.engine.final and g.engine.final[0][0] == 10), "one table: %s" % str(host.engine.final))
	ok(host.engine.won and not games[1].engine.won and host.result.again.visible and not games[1].result.again.visible, "the host won and has the green button")
	ok(int(host.progress.data.net_wins) == 1 and int(host.progress.data.net_kills) == 10 and host.progress.has_weapon("swarm"), "the win brings the Swarm Pod")
	ok(int(games[1].progress.data.net_games) == 1 and int(games[1].progress.data.earned) > 0, "the loser gets XP too: %d" % int(games[1].progress.data.earned))
	ok(FileAccess.file_exists(host.SAVE_PATH), "the waiting fight is still there")
	var pace0: int = server.sent
	var ms := Time.get_ticks_msec()
	host.on_next()
	await _until(func(): return games.all(func(g): return g.phase == "fight" and g.zone == 2), 60.0)
	ok(games.all(func(g): return g.phase == "fight" and g.zone == 2 and not g.result.visible), "NEXT BATTLE: the next place, everywhere")
	print("      %.1f messages a second from three phones" % (float(server.sent - pace0) / ((Time.get_ticks_msec() - ms) / 1000.0)))
	# the host goes: the first guest keeps the clock
	await _until(func(): return games[2].engine.pilots.size() == 2, 8.0)
	host.tbl.lobby.room.leave()
	host.set_process(false)
	await _until(func(): return games[1].engine.judge == 1 and games[2].engine.judge == 1, 6.0)
	ok(games[1].engine.judge == 1 and games[2].engine.judge == 1, "the first guest keeps the clock (%d, %d)" % [games[1].engine.judge, games[2].engine.judge])
	games[1].engine.left = 0.2
	await _until(func(): return games[1].result.visible and games[2].result.visible, 20.0)
	ok(games[1].result.visible and games[2].result.visible, "and the battle ends for both when time is up")
	_done()

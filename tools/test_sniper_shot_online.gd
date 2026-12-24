extends SceneTree
## Sniper Shot online, whole screens, without the network: two copies of the game at one table through the
## fake Realtime server of tools/test_online_table.gd (host, join by code, Start, turns, a kill, the rematch).
##   godot --headless --path . --script res://tools/test_sniper_shot_online.gd      (writes stats: throwaway saves only)
const T = preload("res://tools/test_online_table.gd")
const Eng = preload("res://scripts/games/sniper_shot/sniper_shot_engine.gd")
const GAME := "res://scenes/games/sniper_shot/sniper_shot.tscn"
var fails := 0
var server

func _initialize() -> void:
	_run()

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("FAIL: ", what)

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

## The same duel on both phones, each seeing itself as side 0?
func _agree(a, b, what: String) -> void:
	for s in 2:
		ok(is_equal_approx(a.engine.hp[s], b.engine.hp[1 - s]), "%s: health %s / %s" % [what, a.engine.hp, b.engine.hp])
		ok(JSON.stringify(a.engine.state().cover[s]) == JSON.stringify(b.engine.state().cover[1 - s]), "%s: the same cover on side %d" % [what, s])
	ok(a.engine.turn == 1 - b.engine.turn and a.engine.round_no == b.engine.round_no and a.engine.shots_left == b.engine.shots_left, "%s: the same turn" % what)

func _run() -> void:
	server = T.FakeServer.new()
	root.add_child(server)
	T.FakeRoom.server = server
	var g: Array = []
	for i in 2:
		var n: Node = load(GAME).instantiate()
		root.add_child(n)
		g.append(n)
	await _frames(4)
	for x in g:
		if x.info:
			x.info.close()
		x.tbl.lobby.room_script = T.FakeRoom
	g[0].prefs.arena = 2
	g[1].progress.earn(5000)
	ok(g[1].progress.buy("w", "nyx") and g[1].progress.woman().id == "nyx", "coins buy a sniper and she is chosen")
	ok(g[1].progress.buy("g", "vest"), "coins buy gear")
	g[0].online_host()
	await _frames(6)
	var code: String = str(g[0].tbl.lobby.room.code)
	ok(code.length() == 5, "a five-letter code")
	g[1].online_join()
	g[1].tbl.lobby._name_edit.text = "Guest"
	g[1].tbl.lobby._code_edit.text = code
	g[1].tbl.lobby._on_join()
	await _frames(8)
	g[0].tbl.lobby._on_start()
	paused = false
	await _frames(12)
	for x in g:
		ok(x.mode == "online" and x.started and x.engine != null, "both phones are in the duel")
		ok(x.engine != null and x.engine.arena == 2, "the host's place")
		ok(x.engine != null and x.engine.hp == [100.0, 100.0], "even health, gear or not")
	if fails > 0:
		print("SNIPER SHOT ONLINE TEST: FAIL (%d)" % fails)
		quit(1)
		return
	ok(g[0].engine.turn == 0 and g[1].engine.turn == 1, "the host shoots first")
	ok(g[0].looks[1].id == "nyx", "the host sees the guest's sniper (%s)" % g[0].looks[1].id)
	ok(g[0].names[1] == "Guest", "and her player's name (%s)" % g[0].names[1])
	var sent: int = server.sent
	var t0 := Time.get_ticks_msec()
	for turn in 4:
		var s: int = turn % 2          # who shoots
		var A = g[s]
		var B = g[1 - s]
		ok(await _until(func(): return A.phase == "shoot" and B.phase == "hide", 8.0), "turn %d starts on both (%s / %s)" % [turn + 1, A.phase, B.phase])
		B.engine.body[0].x = 1.5 - turn
		B.engine.body[0].stance = 1
		ok(await _until(func(): return absf(A.engine.body[1].x - (1.5 - turn)) < 0.01 and A.engine.body[1].stance == 1, 3.0), "the shooter sees where she hides")
		for shot in 3:
			ok(await _until(func(): return A.phase == "shoot" and A.cool <= 0.0 and B.phase in ["hide", "after"], 12.0), "ready to fire")
			A.aim = Eng.in_front(Vector2(A.engine.body[1].x, 0.75)) + Vector2(shot * 0.5 - 0.5, 0)
			var left: int = B.engine.shots_left
			A.fire_mine()
			ok(await _until(func(): return B.engine.shots_left < left or B.engine.turn == 0, 3.0), "the shot arrives")
			if shot < 2:
				_agree(A, B, "turn %d shot %d" % [turn + 1, shot + 1])
		await _until(func(): return A.engine.turn == 1 and B.engine.turn == 0, 10.0)
		_agree(A, B, "after turn %d" % (turn + 1))
	print("  %.1f messages a second from two phones" % ((server.sent - sent) * 1000.0 / (Time.get_ticks_msec() - t0)))
	# time runs out: the turn passes on both
	ok(await _until(func(): return g[0].phase == "shoot", 8.0), "the host's turn")
	g[0].left = 0.2
	ok(await _until(func(): return g[0].engine.turn == 1 and g[1].engine.turn == 0, 6.0), "a turn nobody fires in passes")
	# the pause menu does not stop it
	var l0: float = g[1].left
	g[1]._on_pause()
	await _until(func(): return false, 2.2)
	ok(g[1].left < l0 or g[1].phase == "shoot", "the duel runs on under the pause menu")
	g[1].home.resume_play()
	paused = false
	# the end
	g[0].engine.hp[0] = 1.0
	g[1].engine.hp[1] = 1.0
	g[0].engine.body[0] = {"x": 6.6, "stance": 0, "dir": 1}
	await _until(func(): return absf(g[1].engine.body[1].x - 6.6) < 0.01, 3.0)
	g[1].aim = Eng.in_front(Vector2(6.6, 1.2))
	await _until(func(): return g[1].phase == "shoot" and g[1].cool <= 0.0, 4.0)
	g[1].aim = Eng.in_front(Vector2(6.6, 1.2))
	g[1].fire_mine()
	ok(await _until(func(): return g[0].result.visible and g[1].result.visible, 14.0), "both phones show the result (%s / %s)" % [g[0].phase, g[1].phase])
	ok(g[0].engine.winner() == 1 and g[1].engine.winner() == 0, "the guest has won on both")
	ok(g[0].result.next_btn.visible and not g[1].result.next_btn.visible, "only the host has REMATCH")
	g[0].on_next()
	ok(await _until(func(): return g[0].phase == "banner" and g[1].phase == "banner", 4.0), "the rematch starts on both")
	ok(g[0].engine.turn == 1 and g[1].engine.turn == 0 and g[0].engine.arena == 3, "the other one begins, in the next place")
	print("SNIPER SHOT ONLINE TEST: %s (%d failure(s))" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)

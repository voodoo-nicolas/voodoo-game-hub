extends SceneTree

## Close finishes online: does every phone show the same final order? Wave King, Throttle, Road Rage and
## Mini Racers.
##   godot --headless --path . --script res://tools/test_race_finish_online.gd -- --game=wave_kings
##   (or throttle / road_rage / mini_racers; APPDATA on an empty folder: it writes stats and prefs)
## Three copies of the game at one table (the fake server of tools/test_online_table.gd), moved on by hand in steps of
## 40 ms, so nothing depends on how busy the PC is. The server here can be late for one phone (`late`) or lose a
## message (`lose`), as the real one does. The boats do not have to be driven round: `_cross` puts one over the line.

const T = preload("res://tools/test_online_table.gd")
const STEP := 0.04          # (the games cut it into two steps of 20 ms)
const KINDS := {"wave_kings": "boats", "throttle": "bikes", "road_rage": "karts", "mini_racers": "karts"}

## The fake server on this test's clock: race messages wait their turn, everything else goes at once.
class SlowServer extends "res://tools/test_online_table.gd".FakeServer:
	var now := 0.0
	var late := {}          # room -> seconds its messages take
	var lose := []          # names of events nobody gets
	var old_host := false   # the host's phone has the game from before the word: these parts are not in its messages
	var wire: Array = []    # [when, room, message]

	func _send(room: Node, msg: Dictionary) -> void:
		var ev := _event(msg)
		if ev.is_empty():
			super._send(room, msg)
			return
		if str(ev.e) in lose:
			return
		msg = JSON.parse_string(JSON.stringify(msg))
		if old_host and int(ev.get("from", 0)) == 1:
			for key in ["f", "t"] if str(ev.e) in ["k", "fin"] else []:
				if not (key == "t" and str(ev.e) == "k"):      # (Road Rage's "t" in "k" is the trail)
					(_event(msg).p as Dictionary).erase(key)
		# a line keeps its order: nothing overtakes what was sent before it
		var at := now + float(late.get(room, 0.04))
		for w in wire:
			if w[1] == room:
				at = maxf(at, w[0])
		wire.append([at, room, msg])

	func _event(d: Variant) -> Dictionary:
		while d is Dictionary:
			if d.has("e") and d.has("p"):
				return d
			d = d.get("payload")
		return {}

	## Nothing on its way that was sent more than a moment ago.
	func quiet() -> bool:
		return wire.all(func(w): return w[0] <= now + 0.1)

	func deliver() -> void:
		var due := wire.filter(func(w): return w[0] <= now + 0.0001)
		wire = wire.filter(func(w): return w[0] > now + 0.0001)
		for w in due:
			if is_instance_valid(w[1]) and not w[1].offline:
				w[1]._handle(w[2])

var fails := 0
var server: SlowServer
var games: Array = []
var id := "wave_kings"
var counted: Array = []     # per phone: the order at the moment its card came up (what coins and "Online wins" go by)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game="):
			id = a.get_slice("=", 1)
	_run()

func ok(cond: bool, what: String) -> void:
	print("  ok   " if cond else "  FAIL ", what)
	if not cond:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _units(e) -> Array:
	return e.get(KINDS[id])

func _room(i: int) -> Node:
	return games[i].tbl.session

## `secs` of race on all three phones. `cards`: until every card is up and no message is on its way any more.
func _play(secs: float, cards: bool = false) -> void:
	for n in int(round(secs / STEP)):
		server.now += STEP
		server.deliver()
		for i in 3:
			var g = games[i]
			var shown: bool = g.over_shown
			g._process(STEP)
			var tw: Tween = g._over_tw
			if tw != null and tw.is_valid():
				tw.pause()
				tw.custom_step(STEP)
			if g.over_shown and not shown:
				counted[i] = g.engine.results()
		if n % 10 == 0:
			await process_frame
			if cards and games.all(func(g): return g.over_shown) and server.quiet():
				return

func _race(rule: String) -> void:
	server.late.clear()
	server.lose.clear()
	server.old_host = false
	server.wire.clear()
	await create_timer(1.1).timeout      # a race is told from the last one by the second it started in
	games[0].prefs.rule = rule
	games[0]._net_new_race(1)
	await _frames(6)
	counted = [[], [], []]
	for g in games:
		ok(g.mode == "online" and g.engine.rule == rule and not g.engine.done, "a new %s race on phone %d" % [rule, games.find(g)]) if g.engine.rule != rule else null
		g.engine.t = -0.05
	await _play(1.0)

## This phone sees that boat go over the finish line now (its own, or on the host's phone the computer's).
func _cross(phone: int, who: int, at: float = -1.0) -> void:
	var e = games[phone].engine
	var b = _units(e)[who]
	if at >= 0.0:
		e.t = at
	if e.has_method("_finish"):
		e._finish(b)
		return
	b.finished = true
	b.finish_time = e.t
	e.finish_count += 1
	if b.human and e._own_finish < 0.0:
		e._own_finish = e.t
	e.events.append(["finish", b.id, e.finish_count])

## Knockout: the host's phone sends these home, the others hear of it.
func _out(list: Array) -> void:
	var e = games[0].engine
	for who in list:
		if e.has_method("_put_out"):
			e._put_out(_units(e)[who], e.t)
		else:
			e._knock(_units(e)[who], e.t)
		await _play(0.1)

func _place(b, sample: int, side: float) -> void:
	var tr: Dictionary = games[0].engine.track
	var p: Vector3 = tr.pos[sample]
	var r: Vector2 = tr.right[sample]
	b.pos = Vector2(p.x, p.z) + r * side
	b.a = (tr.dir[sample] as Vector2).angle()
	b.idx = sample
	b.prog = float(sample)
	if "lap" in b:
		b.lap = 0

func _ids(g) -> Array:
	return g.result.lines.filter(func(l): return int(l.id) >= 0).map(func(l): return int(l.id))

func _same(what: String, first: int = -1) -> void:
	for g in games:
		ok(g.engine.done and g.over_shown, "%s: phone %d shows its card" % [what, games.find(g)]) if not (g.engine.done and g.over_shown) else null
	var cards := games.map(_ids)
	ok(cards[0].size() == 6 and cards[0] == cards[1] and cards[0] == cards[2], "%s: the same order on every card %s" % [what, str(cards)])
	ok(counted == cards, "%s: coins and wins went by that order %s" % [what, str(counted)])
	var texts := games.map(func(g): return g.result.lines.filter(func(l): return int(l.id) >= 0).map(func(l): return str(l.text)))
	ok(texts[0] == texts[1] and texts[0] == texts[2], "%s: the same times on every card %s" % [what, str(texts)])
	if first >= 0:
		ok(cards.all(func(c): return not c.is_empty() and c[0] == first), "%s: the winner is the one who was first over the line (%d)" % [what, first])

func _run() -> void:
	OS.set_environment("HUB_DEMO", "0")
	server = SlowServer.new()
	root.add_child(server)
	T.FakeRoom.server = server
	for i in 3:
		var g: Node = load("res://scenes/games/%s/%s.tscn" % [id, id]).instantiate()
		root.add_child(g)
		games.append(g)
	await _frames(4)
	for g in games:
		if g.info:
			g.info.close()
		g.tbl.lobby.room_script = T.FakeRoom
	games[0].prefs.speed = 1
	games[0].prefs.rule = "race"
	games[0].online_host(1)
	await _frames(6)
	for k in [1, 2]:
		var lob = games[k].tbl.lobby
		games[k].online_join()
		lob._name_edit.text = "Guest %d" % k
		lob._code_edit.text = str(games[0].tbl.lobby.room.code)
		lob._on_join()
		await _frames(8)
	games[0].tbl.lobby._on_start()
	paused = false
	for g in games:
		g.set_process(false)      # from here on the test moves them
	await _frames(8)
	ok(games.map(func(g): return g.my_id) == [0, 1, 2], "three phones at the table")

	print("1. two people in the same thousandth of a second; the host's \"fin\" is lost")
	await _race("race")
	server.lose = ["fin"]
	_cross(0, 0, 60.0)
	_cross(1, 1, 60.1004)
	_cross(2, 2, 60.1001)
	await _play(9.0, true)
	_same("same thousandth", 0)

	print("2. Knockout, a guest and a computer driver left: the computer is 0.04 s ahead, the news is a second late")
	await _race("ko")
	await _out([3, 5, 0, 2])
	await _play(0.6)
	server.late[_room(1)] = 1.0
	_cross(0, 4)
	await _play(0.04)
	_cross(1, 1)
	await _play(9.0, true)
	_same("knockout, late news", 4)

	print("3. everybody is in, two computer drivers still race; one phone hears nothing for three seconds, \"fin\" is lost")
	await _race("race")
	server.lose = ["fin"]
	for who in [3, 4, 5]:
		_place(_units(games[0].engine)[who], 200 - who * 4, 0.0)
	await _play(0.5)
	_cross(0, 0)
	_cross(2, 2)
	await _play(0.4)
	server.late[_room(1)] = 3.0
	_place(_units(games[0].engine)[5], 260, 0.0)      # the last one passes the others: phone 1 does not know yet
	_cross(1, 1)
	await _play(9.0, true)
	_same("computer drivers still out")

	print("4. Knockout, two guests left, 0.04 s apart; the host hears of the second one first")
	await _race("ko")
	await _out([3, 5, 0, 4])
	await _play(0.6)
	games[1]._net_send = 0.3                          # the first one's message goes out later than the other's
	_cross(1, 1)
	await _play(0.04)
	games[2]._net_send = 0.0
	_cross(2, 2)
	await _play(9.0, true)
	_same("knockout, two guests", 1)

	print("5. the host's phone still has the game from before the fix")
	await _race("race")
	server.old_host = true
	_cross(0, 0)
	await _play(0.1)
	_cross(2, 2)
	await _play(0.1)
	_cross(1, 1)
	await _play(9.0, true)
	ok(games.all(func(g): return g.engine.done and g.over_shown and _ids(g).slice(0, 3) == [0, 2, 1]), "old host: every phone shows the people in their order %s" % str(games.map(_ids)))

	print("6. Knockout: the others are out, this phone's own driver is the autopilot of the tests: its race goes on")
	await _race("ko")
	games[1].review_auto_mine()
	await _out([0, 2])
	await _play(2.0)
	ok(not games[1].engine.done, "phone 1 is still racing")

	print("RACE FINISH ONLINE TEST %s: %s (%d failure(s))" % [id, "PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)

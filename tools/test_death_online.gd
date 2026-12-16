extends SceneTree

## DEATH online (M3) without the network: three copies of the game at one
## table through a fake Realtime server (the classes are copied from
## tools/test_online_table.gd: presence + broadcast, JSON round trip, next
## frame). The host opens Free for all, two guests join by code, Start; each
## phone plays its own crew with the computer's brain (the host's watchers
## only watch), and after every turn all three phones must hold the same
## match. Then: a guest drops out mid-match (the host takes over its turns,
## the guest comes back and gets the match), the match ends with the same
## winner everywhere, the local save is never touched, and Team up puts the
## friends on one side against the host's computer crews.
##   godot --headless --path . --script res://tools/test_death_online.gd
## Records online results in stats_death.json (delete it afterwards).

const DEATH := "res://scenes/games/death/death.tscn"
const DeathAI = preload("res://scripts/games/death/death_ai.gd")
const SAVE := "user://death_save.json"

class FakeServer extends Node:
	var members := {}   # topic -> {presence key: room}
	var metas := {}     # topic -> {presence key: meta}
	var sent := 0

	func receive(room: Node, topic: String, event: String, payload: Dictionary, ref: String) -> void:
		if room.offline:
			return
		match event:
			"phx_join":
				var key := str(payload.config.presence.key)
				if not members.has(topic):
					members[topic] = {}
					metas[topic] = {}
				members[topic][key] = room
				_send(room, {"topic": topic, "event": "phx_reply", "ref": ref, "payload": {"status": "ok", "response": {}}})
				var state := {}
				for k in metas[topic]:
					state[k] = {"metas": [metas[topic][k]]}
				_send(room, {"topic": topic, "event": "presence_state", "payload": state})
			"presence":
				var key2 := str(room.my_id)
				metas[topic][key2] = payload.get("payload", {})
				for r in members[topic].values():
					_send(r, {"topic": topic, "event": "presence_diff", "payload": {"joins": {key2: {"metas": [metas[topic][key2]]}}, "leaves": {}}})
			"broadcast":
				sent += 1
				for k in members.get(topic, {}):
					if members[topic][k] != room:
						_send(members[topic][k], {"topic": topic, "event": "broadcast", "payload": payload})
			"phx_leave":
				drop(room)

	func drop(room: Node) -> void:
		for topic in members:
			for k in members[topic].keys():
				if members[topic][k] == room:
					members[topic].erase(k)
					var m = metas[topic].get(k, {})
					metas[topic].erase(k)
					for r in members[topic].values():
						_send(r, {"topic": topic, "event": "presence_diff", "payload": {"joins": {}, "leaves": {k: {"metas": [m]}}}})

	func _send(room: Node, msg: Dictionary) -> void:
		if not is_instance_valid(room) or room.offline:
			return
		room.call_deferred("_handle", JSON.parse_string(JSON.stringify(msg)))

## OnlineRoom with the socket swapped for the fake server.
class FakeRoom extends "res://scripts/common/online_room.gd":
	static var server: Node
	var offline := false

	func _connect() -> void:
		_channel_joined = false
		_join_channel()

	func _push(topic: String, event: String, payload: Dictionary, ref: String = "") -> void:
		if server and is_instance_valid(server):
			server.receive(self, topic, event, payload, ref if ref != "" else str(_next_ref()))

	func _process(delta: float) -> void:
		if not active or _join_deadline <= 0.0:
			return
		_join_deadline -= delta
		if _join_deadline <= 0.0 and not opponent_present:
			active = false
			server.drop(self)
			join_failed.emit("timeout")

	func leave() -> void:
		if server and is_instance_valid(server):
			server.drop(self)
		active = false
		_channel_joined = false

	## Drops off the network (Android killed it, a tunnel...) and later comes back.
	func go_offline() -> void:
		server.drop(self)
		offline = true

	func come_back() -> void:
		offline = false
		_connect()

var fails := 0
var server: FakeServer
var ais := {}     # game -> {ai, turn}

func _initialize() -> void:
	_run()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	server = FakeServer.new()
	root.add_child(server)
	FakeRoom.server = server
	Engine.time_scale = 6.0
	var marker := FileAccess.open(SAVE, FileAccess.WRITE)   # a local battle the online match must leave alone
	marker.store_string(JSON.stringify({"marker": true}))
	marker = null
	await _table("ffa", 3)
	await _table("team", 2)
	await _table("custom", 2)
	ok(FileAccess.file_exists(SAVE) and "marker" in FileAccess.get_file_as_string(SAVE), "the local save is untouched")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("DEATH ONLINE TEST: %s (%d failure(s))" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)

func _game() -> Node:
	var g: Node = load(DEATH).instantiate()
	root.add_child(g)
	if not ("table" in g):
		ok(false, "the game script loads")
	return g

func _table(kind: String, n: int) -> void:
	var games: Array = []
	for i in n:
		games.append(_game())
	await _frames(3)
	if fails > 0:
		return
	for g in games:
		if g.info:
			g.info.close()
		g.table.lobby.room_script = FakeRoom
	var host: Node = games[0]
	ok(host.table != null, "DEATH has online tables on this app")
	host.crew = 2 if kind == "ffa" else 1   # small crews: a short match (ffa: long enough for the drop-out)
	# (since 2026-12-15 hosting takes the crew size from CREATE GAME's Player crew: set it there, in memory only)
	host.custom = [{"who": "human", "team": 0, "size": host.crew}, {"who": "cpu2", "team": 1, "size": 1}]
	if kind == "custom":   # CREATE GAME online: two people on two teams, a computer crew with the guest
		host.custom = [{"who": "human", "team": 0, "size": 1}, {"who": "human", "team": 1, "size": 1}, {"who": "cpu1", "team": 1, "size": 1}]
		host.rules = host.rules.duplicate()
		host.rules["hp"] = 50
		host.rules["wind"] = 0
	host.map_choice = 0 if kind == "ffa" else 3
	host._host_online(kind)
	await _frames(4)
	var code: String = str(host.table.lobby.room.code)
	ok(code.length() == 5, "%s: the host's lobby has a code" % kind)
	for k in range(1, n):
		var lob = games[k].table.lobby
		games[k]._join_online()
		lob._name_edit.text = "Guest %d" % k
		lob._code_edit.text = code
		lob._on_join()
		await _frames(6)
	ok(host.table.lobby.room.seats.size() == n, "%s: %d people in the lobby" % [kind, n])
	host.table.lobby._on_start()
	paused = false
	await _frames(10)
	for g in games:
		ok(g.mode == "online" and g._online() and not g.waiting, "%s: every phone is in the battle" % kind)
	var e = host.engine
	if kind == "ffa":
		ok(e.teams.size() == n, "ffa: a crew per person")
		var sides := {}
		for t in e.teams:
			sides[int(t["side"])] = true
		ok(sides.size() == n, "ffa: every crew on its own side")
	elif kind == "custom":
		ok(e.teams.size() == 3, "custom: the form's three crews")
		ok(int(e.teams[0]["owner"]) == 1 and int(e.teams[0]["side"]) == 0, "custom: the host plays the first Player crew")
		ok(int(e.teams[1]["owner"]) == 2 and int(e.teams[1]["side"]) == 1, "custom: the guest takes the second Player crew")
		ok(int(e.teams[2]["cpu"]) == 1 and int(e.teams[2]["side"]) == 1, "custom: the computer crew on the guest's team")
		for g in games:
			ok(g.engine.wind_k == 0.0 and int(g.engine.units[0]["hp"]) == 50, "custom: the host's rules on every phone")
	else:
		var people := 0
		var foes := 0
		for t in e.teams:
			if int(t["owner"]) > 0:
				people += 1
				ok(int(t["side"]) == 0, "team: the friends share a side")
			else:
				foes += 1
				ok(int(t["side"]) == 1 and int(t["cpu"]) > 0, "team: computer crews on the other side")
		ok(people == n and foes >= 1, "team: %d friends and %d computer crews" % [people, foes])
	ok(_all_same(games), "%s: same battle on every phone at the start" % kind)
	# M4: the host's turn time reaches everyone; a quick message shows on every phone, once per 3 s
	for g in games:
		ok(is_equal_approx(g.engine.turn_time, host.engine.turn_time), "%s: the host's turn time everywhere" % kind)
	# (old effects leave the front of view.fx as they end: search the whole list, not from an index)
	games[1]._send_emote("nice")
	games[1]._send_emote("gg")   # too soon: dropped
	await _frames(6)
	for k in games.size():
		var got: Array = games[k].view.fx.filter(func(f): return f.get("k") == "num" and str(f.get("text", "")).contains("Nice shot!"))
		var gg: Array = games[k].view.fx.filter(func(f): return f.get("k") == "num" and str(f.get("text", "")).contains("Good game"))
		ok(got.size() == 1 or games[k].banner.text.contains("Nice shot!"), "%s: phone %d shows the message" % [kind, k + 1])
		ok(gg.is_empty(), "%s: phone %d: a second message within 3 s is dropped" % [kind, k + 1])
	print("%s: match state %d bytes as JSON" % [kind, JSON.stringify(host._online_state()).length()])
	var turns := 0
	var last_turn: int = e.turn_no
	var mismatched := 0
	var dropped := false
	var back := false
	var t0 := Time.get_ticks_msec()
	var sent0: int = server.sent
	var turn_at := Time.get_ticks_msec()
	while not host.result_done and Time.get_ticks_msec() - t0 < 1500000:   # (was 15 min: a busy PC ran out of it at turn 36; STUCK still catches a hang)
		for g in games:
			_play(g)
		await process_frame
		if Time.get_ticks_msec() - turn_at > 120000:   # no new turn for 2 minutes: say where it is stuck
			print("STUCK at turn %d" % e.turn_no)
			for g in games:
				var ge = g.engine
				var au: Dictionary = ge.unit()
				print("  phone %d: phase %s turn %d team %d timer %.1f hold %s waiting %s driving %s mine %s cpu_state '%s' projectiles %d mines %d crates %s active %s air %s" % [
					games.find(g) + 1, ge.phase, ge.turn_no, ge.turn_team, ge.timer, ge.hold, g.waiting, g._driving(0.0), g._mine(),
					g.cpu_state, ge.projectiles.size(), ge.mines.size(), str(ge.crates.map(func(c): return c["air"])),
					au.get("name", "-"), au.get("air", "-")])
				for v in ge.units:
					if v["alive"] and v["air"]:
						print("     in the air: %s at %s vel %s air_t %s" % [v["name"], v["pos"], v["vel"], v.get("air_t")])
			break
		if e.turn_no != last_turn:
			turn_at = Time.get_ticks_msec()
			last_turn = e.turn_no
			turns += 1
			await _frames(3)
			var on: Array = games.slice(0, 2) if dropped and not back else games   # the dropped phone is behind, as it should be
			if not _same_turn_start(on):
				print("  ^ after turn %d (phase %s, %d phones compared)" % [turns, e.phase, on.size()])
				mismatched += 1
			if kind == "ffa" and turns == 2 and not dropped:
				games[2].table.session.go_offline()   # Android killed it in a tunnel...
				dropped = true
			elif dropped and not back and turns == 4:
				games[2].table.session.come_back()
				back = true
				# (was _all_same after a flat 12 frames: the live engines may differ while the new driver walks,
				# see _same_turn_start. The returning phone gets the match as it is mid-turn, so its turn-start
				# copy matches the host's from the next turn start on: wait for that, up to 3000 frames)
				var got := -1
				for f in 3000:
					if games[0].engine.phase == "over":
						break
					await _frames(1)
					if _same_turn_start(games):
						got = f + 1
						break
				print("rejoin: the returning guest had the battle after %d frames" % got)
				ok(got > 0, "ffa: the guest who came back has the battle")
	await _frames(12)
	ok(host.result_done, "%s: the battle ended (%d turns)" % [kind, turns])
	ok(mismatched == 0, "%s: same battle after every turn (%d turns differed)" % [kind, mismatched])
	for g in games:
		ok(g.result_done and g.engine.winner == e.winner, "%s: every phone saw the same end (winner side %d)" % [kind, e.winner])
		ok(not g.started or g.mode == "online", "%s: still online" % kind)
	print("%s: %d turns, winner side %d, %d messages (%.1f a turn)" % [kind, turns, e.winner, server.sent - sent0,
			float(server.sent - sent0) / maxf(1.0, turns)])
	# the host starts another battle: everyone gets it
	host._restart()
	await _frames(10)
	for g in games:
		ok(not g.result_done and not g.over_panel.visible, "%s: Play again reaches every phone" % kind)
	ok(_all_same(games), "%s: same new battle everywhere" % kind)
	for g in games:
		g.queue_free()
	await _frames(4)

## The phone whose crew is up plays it with the computer's brain: aim, then fire.
func _play(g: Node) -> void:
	var e = g.engine
	if not g._human_turn() or not e.can_act():
		return
	var st: Dictionary = ais.get(g, {})
	if st.get("turn", -1) != e.turn_no:
		var ai := DeathAI.new()
		ai.start(e, 2, true)
		st = {"ai": ai, "turn": e.turn_no, "shots": 0}
		ais[g] = st
	if st["shots"] > 0:
		if e.rifle_left > 0 and st["shots"] < 2:
			st["shots"] += 1
			g._fire(1.0)
		return
	if not st["ai"].think(8.0):
		return
	var p: Dictionary = st["ai"].plan()
	if not p.has("weapon"):
		p = {"weapon": "launcher", "facing": 1, "angle": 30.0, "power": 0.6, "fuse": 3}
	e.set_weapon(p["weapon"])
	e.set_fuse(int(p["fuse"]))
	e.face(int(p["facing"]))
	e.unit()["turn_t"] = 0.0
	e.set_aim(float(p["angle"]))
	if p.has("target"):
		e.set_target(p["target"])
	st["shots"] = 1
	g._fire(float(p["power"]))

## A crate still falling is a few px apart from phone to phone (frame timing); it lands on the same
## floor, and the turn-start check compares it exactly. Its height is left out here.
func _state(g: Node) -> String:
	var d: Dictionary = g.engine.to_dict()
	for c in d.get("crates", []):
		if c["air"]:
			c.erase("y")
	return JSON.stringify(d)

func _all_same(games: Array) -> bool:
	var a := _state(games[0])
	for g in games.slice(1):
		var b := _state(g)
		if a != b:
			print("  phone %d differs from the host (waiting %s, driving here %s)" % [games.find(g), g.waiting, g._driving(0.0)])
			var da: Dictionary = games[0].engine.to_dict()
			var db: Dictionary = g.engine.to_dict()
			for k in da:
				if JSON.stringify(da[k]) != JSON.stringify(db.get(k)):
					print("  differs: ", k, "  host ", JSON.stringify(da[k]).left(200), "  other ", JSON.stringify(db.get(k)).left(200))
			return false
	return true

## Every phone's copy of the match taken when this turn began (`snapshot`: the driver's own after
## resolving, the others' right after taking the driver's turn end). The live engines can already
## differ by then: the new driver may be walking or aiming.
func _same_turn_start(games: Array) -> bool:
	var a := JSON.stringify(games[0].snapshot)
	for g in games.slice(1):
		if JSON.stringify(g.snapshot) != a:
			print("  phone %d's turn start differs from the host's" % games.find(g))
			return false
	return true

extends SceneTree

## Turned (3D): the people of the city (turned2_folk_data.gd, turned2_folk.gd).
##   python tools/hub.py godot -- --headless --script tools/test_turned2_folk.gd [-- register|town|doors|night]
## register: everybody has a home, a figure, words for every hour, and ways that are still the ways of the map; nobody sits on
## somebody's lap, nobody is at work in their sleep.  town: a day in every quarter.  doors: every home, shop and house she can go into.

const Folk = preload("res://scripts/games/turned2/turned2_folk.gd")
const Data = preload("res://scripts/games/turned2/turned2_folk_data.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const Rooms = preload("res://scripts/games/turned2/turned2_act4_rooms.gd")
const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
const LIVE_USER_FILE := "user://auth_session.json"

var n := 0
var bad := 0
var w
var game: Control

func ok(c: bool, what: String) -> bool:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)
	return c

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var only: String = a[0] if a.size() > 0 else ""
	if only in ["", "register"]:
		_register()
	if only != "register":
		if FileAccess.file_exists(LIVE_USER_FILE):
			print("not on a folder that somebody is signed in on")
			quit(2)
			return
		await _start()
		if only in ["", "town"]:
			await _town()
		if only in ["", "doors"]:
			await _doors()
	print("turned2 folk: %d checks, %d failed" % [n, bad])
	quit(1 if bad > 0 else 0)

# ---------------------------------------------------------------- the register

func _register() -> void:
	var need: Dictionary = Folk.needed()
	var b: Dictionary = Folk.book()
	for x in need.nodes:
		ok(b.nodes.has(x), "no place for %s: run tools/turned2_ways.gd" % x)
	for x in need.ways:
		ok(b.ways.has(x), "no way %s: run tools/turned2_ways.gd" % x)
	for x in need.rounds:
		ok(b.rounds.has(x), "no round %s: run tools/turned2_ways.gd" % x)
	var home := {}
	for pid in Data.PEOPLE:
		var q: Dictionary = Data.PEOPLE[pid]
		ok(ResourceLoader.exists("res://games/turned2/people/%s.glb" % q.f), "%s: no figure %s" % [pid, q.f])
		ok(Data.HOMES.has(q.h) or q.h == "sanatorium", "%s: nobody can live behind %s" % [pid, q.h])
		home[q.h] = int(home.get(q.h, 0)) + 1
		ok(Text.SPEAKERS.has(pid) or Text.SPEAKERS.has(Folk.id_of(pid)), "%s has no name" % pid)
		if q.h != "sanatorium":
			ok(Text.NPC_LINES.has("h_" + pid) or Text.NPC_LINES.has("h_" + Folk.id_of(pid)), "%s says nothing at home" % pid)
	for d in Data.HOMES:
		ok(home.has(d), "nobody lives behind %s" % d)
		if home.has(d):
			ok(home[d] <= Data.PLACES[Data.HOMES[d]].size(), "%s: more people than chairs" % d)
		var t: String = "home:" + d if Data.HOMES[d].begins_with("home_") else Data.HOMES[d]
		ok(Text.PLACES.has(t), "%s has no name" % t)
	# a fortnight, every twelve minutes
	var gone := 0
	for day in range(1, 15):
		var rows := {}
		for pid in Data.PEOPLE:
			for v in (["", "go", "done", "lit"] if pid in ["thief", "bench_man"] else [""]):
				rows[pid + "|" + v] = Folk.stretches(pid, day, v)
				var last := -INF
				for q in rows[pid + "|" + v]:
					if q[1] < q[0] - 0.0001 or absf(q[0] - last) > 0.0001 and last != -INF:
						ok(false, "%s day %d: a hole in the day at %.2f (%s)" % [pid, day, q[0], q])
					last = q[1]
		for step in 120:
			var h := step * 0.2 + 0.05
			var there := {}
			for key in rows:
				var pid: String = key.get_slice("|", 0)
				var st: Dictionary = Folk.at_hour(rows[key], h)
				var z: Array = Data.PEOPLE[pid].z
				var sleeps: bool = h >= z[0] and h < z[1] if z[0] < z[1] else h >= z[0] or h < z[1]
				if st.do != "home":
					gone += 1
					if sleeps and Data.PEOPLE[pid].h != "sanatorium" and not key.ends_with("|go"):
						ok(false, "%s day %d %.1f h: out in the hours of sleep (%s %s)" % [pid, day, h, st.do, st.at])
				if st.do == "at" and not (st.at as String).begins_with("walk:") and not (st.at as String).begins_with("in:") and not (st.at as String).begins_with("visit:") and key.ends_with("|"):
					if there.has(st.at):
						ok(false, "day %d %.1f h: %s and %s both at %s" % [day, h, pid, there[st.at], st.at])
					there[st.at] = pid
	ok(gone > 20000, "they get out of the house")
	print("   a fortnight looked through, %d people" % Data.PEOPLE.size())
	# the shops and rooms are open when somebody is there to open them
	for r in Data.ROOMS:
		if r in ["research"]:
			continue
		var q: Array = Data.ROOMS[r]
		for day in [4, 5, 3]:
			var o: Array = q[3] if Folk.sunday(day) else [q[1], q[2]]
			if o.is_empty():
				continue
			for h in [o[0] + 0.1, (o[0] + o[1]) * 0.5, o[1] - 0.1]:
				var some := false
				for pid in Data.PEOPLE:
					var st: Dictionary = Folk.at_hour(Folk.stretches(pid, day), h)
					some = some or st.do == "at" and (st.at as String).begins_with(r + ":")
				ok(some, "%s, day %d, %.1f h: open, and nobody in it" % [r, day, h])

# ---------------------------------------------------------------- in the game

func go(sec: float) -> void:
	var t := 0.0
	while t < sec:
		w._process(0.05)
		t += 0.05
		if int(t * 20.0) % 8 == 0:
			await process_frame

func settle() -> void:
	var k := 0
	while w.mode == "transition" and k < 4000:
		w._process(0.05)
		k += 1
		if k % 4 == 0 or k > 400:
			await process_frame

func _start() -> void:
	Prefs.test_level = 1 if not "doors" in OS.get_cmdline_user_args() else 3      # (level 3 keeps four places: the doors open faster)
	await process_frame
	game = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(game)
	for i in 12:
		await process_frame
	game.home.play_now(game._new_game)
	while game.world == null:
		await process_frame
	w = game.world
	while w.area == null:
		await process_frame
	w.sync_load = true
	w.set_process(false)
	await jump("roam")

func jump(chapter: String) -> void:
	w.jump_to(chapter)
	var k := 0
	while not (w.area.id == w.CHAPTERS[chapter][0] and w.mode in ["play", "dialogue"]) and k < 3000:
		w._process(0.05)
		k += 1
		await process_frame

func area(id: String, spawn: String, hour: float) -> void:
	w.clock.hour = hour
	w._go_area(id, spawn, false)
	await settle()

func folk():
	return w.act2.city.folk

func seen() -> Array:
	return w._npcs.filter(func(q): return q.visible and q.has_meta("pid")).map(func(q): return q.get_meta("pid"))

## A day in every quarter: whoever should be there is there, on free ground, and says something.
func _town() -> void:
	var met := {}
	for q in [["street", "from_house", Vector3(24, 0, 3.4)], ["street", "from_house", Vector3(-24, 0, 24)], ["street", "from_house", Vector3(104, 0, 9)], ["works", "square", Vector3(80, 0, 48)],
			["works", "mill_street", Vector3(40, 0, 80)], ["harbor", "from_street", Vector3(88, 0, -3.5)]]:
		for h in [7.2, 11.0, 15.4, 18.2, 21.5, 2.0]:
			if not w.area.spawns.has(q[1]) or w.area.id != q[0]:
				await area(q[0], q[1], h)
			w.player.put(Vector3(q[2].x, w.area.ground(q[2]), q[2].z), 0.0)
			w.clock.hour = h
			w.rig.snap(0.0)
			folk()._days = {}
			folk().arrive()
			for pid in folk()._ids:
				if folk()._dist.get(pid, INF) < 40.0 and not pid in seen() and seen().size() < Folk.CROWD[1]:
					ok(false, "%s %.1f h: %s should be seen" % [q[0], h, pid])
			var was := {}
			for r in w._npcs:
				if r.visible and r.has_meta("pid"):
					was[r.get_meta("pid")] = r.position
			await go(3.0)
			for r in w._npcs:
				if not r.visible or not r.has_meta("pid"):
					continue
				var pid: String = r.get_meta("pid")
				met[pid] = true
				var st: Dictionary = folk().state(pid)
				ok(absf(r.position.y - w.area.ground(r.position)) < 0.5, "%s %.1f h: %s is in the air (%s)" % [q[0], h, pid, r.position])
				if st.has("way"):
					ok(was.has(pid) and r.position.distance_to(was[pid]) > 1.0 or not was.has(pid), "%s %.1f h: %s does not get on (%s)" % [q[0], h, pid, st.at])
					ok(w.area.is_free(r.position, 0.10), "%s %.1f h: %s walks through something at %s" % [q[0], h, pid, r.position])
				_says(r, "%s %.1f h" % [q[0], h])
			print("   %s %s %.1f h: %d people" % [q[0], q[2], h, seen().size()])
	print("   met out of doors: %d of %d" % [met.size(), Data.PEOPLE.size()])

func _says(r, where: String) -> void:
	w.hud.clear_caption()
	w.mode = "play"
	var talks: bool = w.act2.talk(r)
	if w.mode == "dialogue":
		w.dlg.active = false
		w.mode = "play"
		w.act2.after_scene("none")
		ok(true, "")
		return
	var line: Dictionary = Text.NPC_LINES.get(r.id, {})
	ok(talks and w.hud.caption_busy() or not talks and not line.is_empty(), "%s: %s has nothing to say" % [where, r.get_meta("pid")])
	r.quiet()

## Every door she can go through, on both roads.
func _doors() -> void:
	for d in (Data.HOMES if OS.get_cmdline_user_args().size() < 2 else Array(OS.get_cmdline_user_args().slice(1))):
		if Data.HOMES[d] in ["hunter_home", "vampires", "devotees"]:
			continue
		var h := -1.0
		var street: String = folk().house_in(d)
		for t in [19.6, 20.2, 12.0, 8.5, 6.9, 18.9, 16.0, 21.2, 5.6]:      # when is somebody up?
			w.clock.day = 5
			w.clock.hour = t
			if not (folk().behind(d)[0] as Array).is_empty():
				h = t
				break
		if not ok(h >= 0.0, "nobody is ever up behind %s" % d):
			continue
		await area(street, "at_" + d, h)
		var c: Dictionary = w._nearest_interact()
		ok(c.get("id", "") == "home:" + d, "%s: at the door she touches %s" % [d, c.get("id", "nothing")])
		w.clock.hour = h
		w._interact({"id": "home:" + d, "verb": "knock"})
		var m: String = w.mode
		await settle()
		if not ok(w.area.id == Data.HOMES[d] and w.engine.visit == d, "%s: nobody lets her in at %.1f h (%s, %s, %s, %s, %s)" % [d, h, w.area.id, m, w.mode, w.clock.hour, w.hud._cap]):
			continue
		var who: Array = seen()
		ok(not who.is_empty(), "%s: an empty room" % d)
		for r in w._npcs:
			if r.visible:
				_says(r, d)
		await go(1.0)
		w._interact({"id": w.area.id + "_exit", "verb": "door"})
		await settle()
		ok(w.area.id == street and w.player.position.distance_to(folk()._outside(d)[0]) < 1.0, "%s: she does not come out where she went in" % d)
	print("   every home has let her in")
	for r in Data.ROOMS:
		if r == "research":
			continue
		var q: Array = Data.ROOMS[r]
		var street: String = folk().house_in(q[0])
		await area(street, "from_" + r, clampf((q[1] + q[2]) * 0.5, 0.0, 23.0))
		w.clock.day = 5
		w._interact({"id": r + "_door", "verb": "enter"})
		await settle()
		if not ok(w.area.id == r, "%s does not let her in" % r):
			continue
		ok(not seen().is_empty(), "%s: nobody in it" % r)
		for p in w._npcs:
			if p.visible:
				_says(p, r)
		w._interact({"id": r + "_exit", "verb": "door"})
		await settle()
		ok(w.area.id == street, "%s: she does not come out again" % r)
		if q[2] - q[1] < 24.0:
			w.clock.hour = fposmod(q[2] + 0.6, 24.0)
			w._interact({"id": r + "_door", "verb": "enter"})
			ok(w.mode == "play" and w.hud.caption_busy(), "%s is open at %.1f h" % [r, w.clock.hour])
			w.hud.clear_caption()
	print("   every place of work has let her in and shut again")

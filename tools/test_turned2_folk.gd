extends SceneTree

## Turned (3D): the people of the city (turned2_folk_data.gd, turned2_folk.gd).
##   godot --headless --path . --script res://tools/test_turned2_folk.gd [-- register|town [place ...]|doors [door ...]|special|bite|beasts|lids|shelters]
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
		if only in ["", "special"]:
			await _special()
		if only in ["", "bite"]:
			await _bite()
		if only in ["", "beasts"]:
			await _beasts()
		if only in ["", "lids"]:
			await _lids()
		if only in ["", "shelters"]:
			await _shelters()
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
		ok(Data.HOMES.has(q.h) or q.h == "sanatorium" or (q.h as String).begins_with("sw_hole_"), "%s: nobody can live behind %s" % [pid, q.h])
		home[q.h] = int(home.get(q.h, 0)) + 1
		ok(Text.SPEAKERS.has(pid) or Text.SPEAKERS.has(Folk.id_of(pid)), "%s has no name" % pid)
		if q.h != "sanatorium" and not (q.h as String).begins_with("sw_hole_"):      # (nobody can knock at a hole in the sewer)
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
		if k > 400:
			OS.delay_msec(5)
	ok(w.mode != "transition", "the way to %s never ends" % w._tr_area)

func _start() -> void:
	Prefs.test_level = 3 if "doors" in OS.get_cmdline_user_args() or "shelters" in OS.get_cmdline_user_args() or "lids" in OS.get_cmdline_user_args() else 1      # (level 3 keeps four places: the doors open faster)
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
		if k > 400:                                       # (the place is planned on a thread: on a busy computer that takes its time)
			OS.delay_msec(10)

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
			["works", "mill_street", Vector3(40, 0, 80)], ["harbor", "from_street", Vector3(88, 0, -3.5)],
			["hill", "square", Vector3(-5, 0, -40)], ["hill", "cemetery", Vector3(66, 0, -48)], ["hill", "cloister", Vector3(-53, 0, -47)], ["rail", "yard", Vector3(-52, 0, 92)], ["rail", "cinder_row", Vector3(-40, 0, 143)],
			["rail", "gasworks", Vector3(-95, 0, 90)], ["sewer", "hatch_lane", Vector3(-20, 0, 106)], ["sewer", "hatch_harbor", Vector3(74, 0, 27)]]:
		if OS.get_cmdline_user_args().size() > 1 and not q[0] in OS.get_cmdline_user_args():
			continue
		for h in [7.2, 11.0, 15.4, 18.2, 21.5, 2.0]:
			if not w.area.spawns.has(q[1]) or w.area.id != q[0]:
				await area(q[0], q[1], h)
			w.player.put(Vector3(q[2].x, w.area.ground(q[2]), q[2].z), 0.0)
			w.clock.hour = h
			w.rig.snap(0.0)
			folk()._days = {}
			folk().arrive()
			for r in w._npcs:                                # (hours at one go: whoever stood about already is set down where the clock has them)
				if r.visible and r.has_meta("pid") and folk().state(r.get_meta("pid")).has("way"):
					folk()._put(r.get_meta("pid"), r)
			for pid in folk()._ids:
				if folk()._dist.get(pid, INF) < 40.0 and not pid in seen() and seen().size() < Folk.CROWD[1]:
					ok(false, "%s %.1f h: %s should be seen" % [q[0], h, pid])
			var was := {}
			for r in w._npcs:
				if r.visible and r.has_meta("pid"):
					was[r.get_meta("pid")] = r.position
			var far := {}                                     # (who turns round at the end of a beat is back where they were after 3 s: so each second counts)
			for _i in 3:
				await go(1.0)
				for r in w._npcs:
					if r.visible and was.has(r.get_meta("pid", "")):
						far[r.get_meta("pid")] = maxf(far.get(r.get_meta("pid"), 0.0), r.position.distance_to(was[r.get_meta("pid")]))
			for r in w._npcs:
				if not r.visible or not r.has_meta("pid"):
					continue
				var pid: String = r.get_meta("pid")
				met[pid] = true
				var st: Dictionary = folk().state(pid)
				ok(absf(r.position.y - w.area.ground(r.position)) < 0.5, "%s %.1f h: %s is in the air (%s)" % [q[0], h, pid, r.position])
				if st.has("way"):
					ok(not was.has(pid) or far.get(pid, 0.0) > 1.0, "%s %.1f h: %s does not get on (%s)" % [q[0], h, pid, st.at])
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
		if h < 0.0:                                                       # (some are in for an hour or two only: the whole day, then)
			var up: PackedStringArray = []
			for i in 144:
				w.clock.hour = i / 6.0
				if not (folk().behind(d)[0] as Array).is_empty():
					h = w.clock.hour if h < 0.0 else h
					up.append("%.1f" % w.clock.hour)
			print("   %s: up at home at %s" % [d, " ".join(up)])
			w.clock.hour = maxf(h, 0.0)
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
		_things(r)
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

# ---------------------------------------------------------------- she feeds (turned2_bite.gd) and the animals (turned2_beasts.gd)

func bite():
	return w.act2.city.bite

## Only these are about, and she stands so far behind (or before) the first of them.
func alone(place: String, h: float, day: int, who: Array, gap: float):
	w.clock.day = day
	w.clock.hour = h
	var at: Array = folk().find(who[0])
	await area(place, w.area.spawns.keys()[0] if w.area.id == place else {"street": "from_house", "works": "square", "harbor": "from_street", "hill": "square", "rail": "yard", "sewer": "hatch_lane"}[place], h)
	w.clock.day = day
	w.clock.hour = h
	folk()._days = {}
	folk()._ids = who
	for r in w._npcs:
		if not r.has_meta("pid") or not r.get_meta("pid") in who:
			r.visible = false
	w.act2.city._lines = []
	w.hud.clear_caption()
	at = folk().find(who[0])
	w.player.put(Vector3(at[1].x, w.area.ground(at[1]), at[1].z + 3.0), 0.0)
	folk().arrive()
	for r in w._npcs:
		if r.visible and r.get_meta("pid", "") == who[0]:
			behind_her(r, gap)
			bite().clear()
			return r
	ok(false, "%s is not about at %.1f h" % [who[0], h])
	return null

func behind_her(r, gap: float) -> void:
	var p: Vector3 = r.position - r.ahead() * gap
	w.player.put(Vector3(p.x, w.area.ground(p), p.z), r.yaw)
	w.rig.snap(r.yaw)

func _blood(x: float) -> void:
	w.engine.blood = x

func _bite() -> void:
	await jump("roam_fed")
	ok(w.engine.path == "embrace" and bite().on(), "she is not on the road of the three")
	# the thirst comes back by itself
	w.act2.city._lines = []
	w.engine.blood = 80.0
	var h0: float = w.clock.hour
	await go(20.0)
	ok(w.engine.blood < 79.7 and w.engine.blood > 78.5, "20 s cost her %.2f Blood" % (80.0 - w.engine.blood))
	ok(w.clock.hour != h0, "(a change of place that never ends?) the clock stands still (%s in %s, frozen %s, card %s, thought %s)" % [w.mode, w.area.id, w._frozen(), w._card_open(), w.hud._cap])
	# whom she may bite, and from where
	var r = await alone("street", 11.0, 5, ["gent"], 1.1)
	if r != null:
		_blood(60.0)
		ok(bite().verb(r) == "feed", "behind the gentleman: %s" % bite().verb(r))
		ok(w._nearest_interact().get("verb", "") == "feed", "the button says %s" % w._nearest_interact().get("verb", "nothing"))
		behind_her(r, -1.1)
		bite()._seen_verb = ""
		ok(bite().verb(r) == "", "she could bite him to his face")
		behind_her(r, 1.1)
		_blood(97.0)
		ok(bite().verb(r) == "", "she is not thirsty")
		_blood(60.0)
		w._interact(w._nearest_interact())
		ok(w.mode == "feed" and bite().pid == "gent", "it does not begin")
		await go(1.0)
		var stopped := false
		for i in 160:
			w.press_a()
			await go(0.05)
			if w.mode == "play":
				stopped = true
				break
		ok(stopped and w.engine.has_flag("bit:gent:5") and not w.engine.has_flag("dead:gent"), "she cannot let go of him")
		ok(w.engine.blood > 72.0, "it gave her %.1f" % (w.engine.blood - 60.0))
		ok(bite().verb(r) == "", "twice on one day")
		var was: Vector3 = r.position
		await go(14.0)
		ok(r.position.distance_to(was) > 2.0 and not folk()._pinned.has("gent"), "he does not walk on (%.1f m)" % r.position.distance_to(was))
	# he hears her run
	r = await alone("street", 11.0, 9, ["gent"], 3.0)
	if r != null:
		_blood(60.0)
		w._vel = 4.0
		for i in 20:
			bite()._listen(0.05)
		ok(bite()._aware.has(r), "he does not hear her run")
		behind_her(r, 1.1)
		ok(bite().verb(r) == "", "she can bite somebody who knows that she is there")
		w._vel = 0.0
	# never a child, and never somebody the story knows
	for q in [["boy", 11.0], ["paper_boy", 9.0], ["constable", 11.0]]:
		r = await alone("street", q[1], 5, [q[0]], 1.0)
		if r != null:
			_blood(30.0)
			ok(bite().verb(r) == "", "%s may be bitten" % q[0])
	# too late
	r = await alone("street", 16.5, 5, ["widow"], 1.1)
	if r != null:
		_blood(40.0)
		w._interact({"id": "npc:widow", "verb": "feed", "npc": r})
		await go(13.5)
		ok(w.mode == "play" and w.engine.has_flag("dead:widow"), "she lives (%s)" % w.mode)
		ok(w.engine.blood > 90.0, "and it was for nothing")
		ok(not folk().lives("widow") and not r in w._npcs and bite().bodies.size() == 1, "the dead walk")
		ok((folk().household("sq_e3") as Array).find("widow") < 0, "she still has a home")
		await go(2.0)
		ok(r.who.clip == "Death01" and r.visible, "she does not lie there (%s)" % r.who.clip)
		folk()._ids = ["gent"]
		await go(1.0)
		w.clock.day = 6
		ok(folk().somebody_died(), "nobody talks about it")
		await area("street", "from_house", 16.5)
		folk().arrive()
		ok(not "widow" in seen(), "she is back")
		w.clock.day = 8
		w.clock.hour = 16.0
		folk()._returns()
		ok(not folk().lives("widow"), "she is back before the three days are over")
		w.engine.from_dict(JSON.parse_string(JSON.stringify(w.engine.to_dict())))
		w.clock.hour = 16.9
		folk()._returns()
		ok(folk().lives("widow") and (folk().household("sq_e3") as Array).find("widow") >= 0, "she does not come back after three days")
		r = await alone("street", 16.95, 8, ["widow"], 1.1)
		if r != null:
			w.act2.talk(r)
			ok(str(w.hud._cap.get("text", "")) == w.tr(Text.DIALOGUE["sV_12"]), "she has nothing to say about it (%s)" % w.hud._cap)
			w.hud.clear_caption()
			w.act2.talk(r)
			ok(str(w.hud._cap.get("text", "")) != w.tr(Text.DIALOGUE["sV_12"]), "she says it twice")
		w.engine.flags["dead:gent"] = true                            # (a save from before pack 6)
		folk()._returns()
		ok(not folk().lives("gent") and not w.engine.flags["dead:gent"] is bool, "an old save: he is back at once, or never")
		w.clock.day = 12
		folk()._returns()
		ok(folk().lives("gent"), "an old save: he never comes back")
		ok(w.get_children().filter(func(x): return x is CharacterBody3D and x != w.player and x != w._follower and not x in w._npcs and not x.is_queued_for_deletion()).is_empty(), "the dead come along")
	# seen
	r = await alone("street", 11.0, 12, ["gent", "constable"], 1.1)
	if r != null:
		var law = folk().fetch("constable")
		ok(law != null, "no constable")
		if law != null:
			_blood(60.0)
			w.act2.city._show(law, true)
			folk()._pinned["constable"] = true
			var to: Vector3 = w.player.position - r.ahead() * 6.0
			law.put(Vector3(to.x, w.area.ground(to), to.z), r.yaw)
			bite()._seen_verb = ""
			ok(bite().verb(r) == "feed_seen", "under the eyes of the law: %s" % bite().verb(r))
			w._interact({"id": "npc:gent", "verb": "feed_seen", "npc": r})
			ok(bite().wanted() and bite().chaser == law and w.mode == "play", "nobody minds (%s)" % w.mode)
			ok(w.engine.to_dict().get("wanted", 0.0) > 0.0, "it is not kept")
			w.engine.has_flag("")
			await go(0.6)
			ok(w.hud.wanted, "it does not stand beside the clock")
			var b: float = w.engine.blood
			for i in 400:
				await go(0.05)
				if w.mode == "transition":
					break
			ok(w.mode == "transition", "he does not catch her")
			await settle()
			ok(w.area.id == "house" and not bite().wanted() and w.engine.blood < b * 0.75, "and nothing comes of it (%s, %.0f of %.0f)" % [w.area.id, w.engine.blood, b])
			await go(0.2)
			ok(str(w.hud._cap.get("text", "")) == w.tr(Text.DIALOGUE["sH_437"]), "she does not say how she got away (%s)" % w.hud._cap)
			await go(3.0)
			ok(w.mode == "play", "she cannot go on after it")
	# she gets away, and a day later nobody knows her
	r = await alone("street", 11.0, 15, ["constable"], 9.0)
	if r != null:
		w.engine.wanted = bite().now() + 24.0
		r.put(r.position, r.yaw + PI)
		folk()._pinned["constable"] = true
		await go(0.6)
		ok(bite().chaser == r, "he does not know her")
		var far := Vector3(-24.0, 0, 24.0) if r.position.x > 30.0 else Vector3(104.0, 0, 9.0)
		w.player.put(Vector3(far.x, w.area.ground(far), far.z), 0.0)
		await go(6.0)
		ok(bite().chaser == null and bite().wanted(), "she never gets away")
		w.clock.day = 17
		await go(0.3)
		ok(w.engine.wanted == 0.0, "it is never forgotten")
	# asleep, where she has been before
	await area("works", "square", 2.0)
	var d := ""
	for x in Data.HOMES:
		if folk().house_in(x) == "works" and (folk().behind(x)[0] as Array).is_empty() and (folk().behind(x)[1] as Array).any(func(p): return Data.PEOPLE[p].get("bite", false)):
			d = x
			break
	if ok(d != "", "nobody sleeps in the works quarter"):
		w._interact({"id": "home:" + d, "verb": "knock"})
		await go(3.0)
		ok(w.area.id == "works", "she goes into a house that never let her in")
		w.engine.set_flag("in:" + d)
		w._interact({"id": "home:" + d, "verb": "knock"})
		await go(2.2)
		await settle()
		ok(w.area.id == Data.HOMES[d], "%s: she does not get in" % d)
		_blood(50.0)
		var any := false
		for p in w._npcs:
			if p.visible and Data.PEOPLE[p.get_meta("pid", "boy")].get("bite", false):
				w.player.put(p.position + p.ahead() * 0.9, p.yaw + PI)
				any = any or bite().verb(p).begins_with("feed")
		ok(any, "%s: nobody there she could feed on" % d)
	print("   the feeding has been gone through")

func _beasts() -> void:
	await jump("roam_fed")
	var b = w.act2.city.beasts
	for q in [["street", "from_house"], ["works", "square"], ["harbor", "from_street"], ["hill", "square"], ["rail", "yard"], ["sewer", "hatch_lane"]]:
		await area(q[0], q[1], 22.5)
		for seg in b.RATS[q[0]]:
			for u in [0.0, 0.5, 1.0]:
				var p: Vector2 = (seg[0] as Vector2).lerp(seg[1], u)
				ok(w.area.is_free(Vector3(p.x, w.area.ground(Vector3(p.x, 0, p.y)), p.y), 0.09), "%s: a rat in the wall at %s" % [q[0], p])
		var seg: Array = b.RATS[q[0]][0]
		var m: Vector2 = (seg[0] as Vector2).lerp(seg[1], 0.5)
		var nm: Vector2 = (seg[1] - seg[0] as Vector2).orthogonal().normalized()
		for s in [0.8, -0.8]:
			var p := Vector3(m.x + nm.x * s, 0, m.y + nm.y * s)
			if w.area.is_free(Vector3(p.x, w.area.ground(p), p.z)):
				w.player.put(Vector3(p.x, w.area.ground(p), p.z), 0.0)
				break
		folk()._ids = []
		for r in w._npcs:
			r.visible = false
		_blood(50.0)
		var got := false
		for i in 60:
			await go(0.5)
			if b._rats[0].node != null and b._rats[0].node.visible:      # it has stopped before her: she takes the last step
				var to: Vector3 = b._rats[0].node.position
				w.player.put(to + (w.player.position - to).normalized() * 0.7, 0.0)
				await go(0.1)
			var c: Dictionary = w._nearest_interact()
			if str(c.get("id", "")).begins_with("rat:"):
				w._interact(c)
				got = true
				break
		ok(got and w.engine.blood > 55.0, "%s: no rat comes (%.0f)" % [q[0], w.engine.blood])
	# by day: the dogs and the cats on their rounds, on both roads
	for chapter in ["roam", "roam_fed"]:
		await jump(chapter)
		b = w.act2.city.beasts
		var met := {}
		for q in [["street", "from_house"], ["works", "square"]]:
			await area(q[0], q[1], 11.0)
			w.engine.hp = w.engine.max_hp
			for d in b._dogs + b._cats:
				var def = b.DOGS[d.k] if d in b._dogs else b.CATS[d.i]
				var id: String = str(def.get("round", def.get("with", ""))) if def is Dictionary else def[0]
				var ring: Array = Folk.book().rounds.get(id, [])
				if ring.is_empty():
					continue
				d.s = 0.0
				var p: Vector2 = Folk.along(ring, 0.0)[0]
				if Folk.Tunnels.side(p.x, p.y) != w.area.id:
					continue
				w.player.put(Vector3(p.x, w.area.ground(Vector3(p.x, 0, p.y)), p.y) + Vector3(0, 0, 2.2), 0.0)
				w.rig.snap(PI)
				folk().arrive()
				await go(1.5)
				if d.node == null or not d.node.visible:
					ok(false, "%s: nobody on the round %s" % [q[0], id])
					continue
				met[id] = true
				ok(absf(d.node.position.y - w.area.ground(d.node.position)) < 0.15, "%s flies" % id)
				if d in b._dogs and chapter == "roam":
					w.act2.city._lines = []
					w.player.put(d.node.position + Vector3(0.8, 0, 0), 0.0)
					await go(0.2)
					ok(b.hidden("dog:%d" % d.k) == 0, "%s: he does not let himself be stroked" % id)
					w._interact({"id": "dog:%d" % d.k, "verb": "pet"})
					ok(w.hud.caption_busy() and b.hidden("dog:%d" % d.k) == 1, "%s: nothing comes of it" % id)
		print("   %s: %s" % [chapter, met.keys()])

## Whatever can be touched in a room has something to say, and in both languages.
func _things(where: String) -> void:
	for q in w.area.interacts:
		if q.id.ends_with("_exit") or q.id in ["ward_bed"]:
			continue
		w.hud.clear_caption()
		w._interact(q)
		if w.mode == "play":
			ok(w.hud.caption_busy(), "%s: %s says nothing" % [where, q.id])

## [door, hour, does she get in, an hour at which she has to be out again (-1: she may stay)] on the two roads.
func _special() -> void:
	for road in [["roam", [["hs_hunter", 9.0, false, -1.0], ["hs_hunter", 17.0, true, -1.0], ["hs_vampires", 12.6, true, 18.6], ["hs_vampires", 10.0, false, -1.0], ["hs_vampires", 22.0, false, -1.0], ["hs_devotees", 6.0, true, -1.0],
			["research", 11.0, true, 20.1], ["research", 23.0, false, -1.0]]],
			["roam_fed", [["hs_hunter", 22.0, true, 4.3], ["hs_hunter", 12.0, false, -1.0], ["hs_vampires", 23.0, true, -1.0], ["hs_devotees", 6.0, true, -1.0], ["research", 23.0, true, -1.0]]]]:
		await jump(road[0])
		w.engine.tolerance_bonus = 9000.0
		for q in road[1]:
			var d: String = q[0]
			var room: String = "research" if d == "research" else Data.HOMES[d]
			var node: String = Data.ROOMS["research"][0] if d == "research" else d
			var street: String = folk().house_in(node)
			w.clock.day = 5
			await area(street, "from_research" if d == "research" else "at_" + d, q[1])
			w.clock.hour = q[1]
			w._interact({"id": "research_door", "verb": "enter"} if d == "research" else {"id": "home:" + d, "verb": "knock"})
			await go(3.0)
			await settle()
			if not ok((w.area.id == room) == q[2], "%s: %s at %.1f h: she is in %s (%s)" % [road[0], d, q[1], w.area.id, w.hud._cap]):
				continue
			if not q[2]:
				ok(w.hud.caption_busy(), "%s: %s at %.1f h: not a word" % [road[0], d, q[1]])
				continue
			_things(room)
			for r in w._npcs:
				if r.visible and r.has_meta("pid"):
					_says(r, d)
			if q[3] >= 0.0:
				w.hud.clear_caption()
				w.clock.hour = q[3]
				await go(1.0)
				ok(w.hud.caption_busy(), "%s: %s: nothing warns her" % [road[0], d])
				await go(5.0)
				await settle()
				ok(w.area.id == street, "%s: %s: she stays (%s)" % [road[0], d, w.area.id])
	print("   the houses with a story of their own have been gone through")

## A moment later, with nothing else on her mind: what she thinks now.
func thinks(id: String) -> String:
	if str(w.hud._cap.get("text", "")) == w.tr(Text.DIALOGUE[id]):
		return w.hud._cap.text
	w.act2.city._lines = w.act2.city._lines.slice(-2)
	w.hud.clear_caption()
	await go(0.3)
	return str(w.hud._cap.get("text", ""))

## Every lid: down from where it lies in the street and up again, at noon (a covered way may begin right beside it).
func _lids() -> void:
	var Hatches = load("res://scripts/games/turned2/turned2_hatches.gd")
	await jump("roam_fed")
	var places := {}
	for h in Hatches.ALL:
		places[Hatches.ALL[h][0]] = places.get(Hatches.ALL[h][0], []) + [h]
	for p in places:
		for h in places[p]:
			w.engine.blood = 80.0
			await area(p, "hatch_" + h, 12.0)
			var c: Dictionary = w._nearest_interact()
			ok(c.get("id", "") == "hatch:" + h and c.get("verb", "") == "climb_down", "%s: at the lid %s she touches %s" % [p, h, c.get("id", "nothing")])
			w._interact({"id": "hatch:" + h, "verb": "climb_down"})
			await settle()
			ok(w.area.id == "sewer", "%s leads to %s" % [h, w.area.id])
			await go(0.5)
			w._interact({"id": "hatch:" + h, "verb": "climb_up"})
			await settle()
			ok(w.area.id == p, "up at %s she comes out in %s" % [h, w.area.id])
	print("   %d lids in %d quarters, down and up" % [Hatches.ALL.size(), places.size()])

## The lids, the marks over their heads, and where she sleeps by day.
func _shelters() -> void:
	var Shelters = load("res://scripts/games/turned2/turned2_shelters.gd")
	var Hatches = load("res://scripts/games/turned2/turned2_hatches.gd")
	await jump("roam")
	var sh = w.act2.city.shelters
	await area("hill", "from_crypt", 12.0)
	var c: Dictionary = w._nearest_interact()
	ok(c.get("id", "") == "shelter:crypt", "before the crypt she touches %s" % c.get("id", "nothing"))
	w._interact(c)
	ok(w.area.id == "hill" and w.mode == "play" and str(w.hud._cap.get("text", "")) == w.tr(Text.DIALOGUE["sV_20"]), "on the hunter's road she lies down in a coffin")
	w.act2.city.marks.tick(1.0)
	ok(w.act2.city.marks._on.is_empty(), "marks on the hunter's road")
	await jump("roam_fed")
	sh = w.act2.city.shelters
	# down, across the city at noon, and up again
	await area("street", "hatch_square", 12.0)
	c = w._nearest_interact()
	ok(c.get("id", "") == "hatch:square" and c.get("verb", "") == "climb_down", "at the lid she touches %s" % c)
	w._interact(c)
	await settle()
	ok(w.area.id == "sewer" and w.area.in_shade(w.player.position, Vector3(0.3, 0.8, 0.2)), "the sewer is no shade")
	var said: String = await thinks("sV_7")
	ok(w._shaded or w._sun_mix < 0.01, "the sun finds her in the sewer")
	ok(said == w.tr(Text.DIALOGUE["sV_7"]), "nothing to say about the sewer (%s)" % w.hud._cap)
	for h in Hatches.ALL:
		w.player.put(w.area.spawns["hatch_" + h][0], w.area.spawns["hatch_" + h][1])
		c = w._nearest_interact()
		ok(c.get("id", "") == "hatch:" + h and c.get("verb", "") == "climb_up", "at the ladder %s she touches %s" % [h, c.get("id", "nothing")])
	w._interact({"id": "hatch:station", "verb": "climb_up"})
	await settle()
	ok(w.area.id == "rail" and w._nearest_interact().get("id", "") == "hatch:station", "the ladder leads to %s" % w.area.id)
	# the five beds
	w.engine.set_flag("thirst_told")                             # (or that comes first: below half her Blood she says so, once)
	for s in Shelters.ALL:
		var q: Array = Shelters.ALL[s]
		w.engine.hp = 11.0
		w.engine.blood = 40.0
		w.engine.wanted = bite().now() + 20.0
		if s == "den":
			await area("sewer", "bedside", 12.0)
		else:
			await area(q[1], "from_" + s, 12.0)
			c = w._nearest_interact()
			if not ok(c.get("id", "") == "shelter:" + s and c.get("verb", "") == "enter", "%s: at its door she touches %s" % [s, c.get("id", "nothing")]):
				continue
			w._interact(c)
			await settle()
		ok(w.area.id == q[0], "%s: she does not get in (%s)" % [s, w.area.id])
		said = await thinks(q[2])
		ok(Shelters.known(w.engine, s) and said == w.tr(Text.DIALOGUE[q[2]]), "%s: not a word about it (%s)" % [s, w.hud._cap])
		ok(Text.PLACES.has(w.act2.title()), "%s has no name" % w.act2.title())
		w.player.put(w.area.spawns["bedside"][0], w.area.spawns["bedside"][1])
		c = w._nearest_interact()
		if not ok(c.get("id", "") == "shelter_bed" and c.get("verb", "") == "rest", "%s: at the bed she touches %s" % [s, c.get("id", "nothing")]):
			continue
		var day: int = w.clock.day
		w._interact(c)
		ok(w.mode == "dialogue", "%s: she does not lie down" % s)
		for i in 120:
			w.press_a()                                           # (the first choice: until it is dark)
			await go(0.1)
			if w.mode == "transition":
				break
		await settle()
		await go(0.3)
		ok(w.area.id == q[0] and w.mode == "play", "%s: she wakes in %s (%s)" % [s, w.area.id, w.mode])
		ok(absf(w.clock.hour - 20.0) < 0.2 and w.clock.day == day, "%s: she wakes at %.1f h" % [s, w.clock.hour])
		ok(w.engine.shelter == s and w.engine.hp == w.engine.max_hp and sh.rested(s), "%s: it has done nothing for her" % s)
		ok((w.engine.blood > 60.0) == (s == "den"), "%s: %.0f Blood" % [s, w.engine.blood])
		ok((w.engine.wanted == 0.0) == (s == "shut_house"), "%s: wanted until %.1f" % [s, w.engine.wanted])
		ok((w.engine.sun_k < 1.0) == (s == "crypt"), "%s: the sun burns her %.1f times" % [s, w.engine.sun_k])
		var kept: Dictionary = JSON.parse_string(JSON.stringify(w.engine.to_dict()))
		ok(kept.shelter == s and kept.rest.kind == s, "%s: it is not kept" % s)
		ok(w.act2.city.shelters.home()[0] == q[0], "%s: she would come to in %s" % [s, w.act2.city.shelters.home()])
		if s != "den":
			w._interact({"id": w.area.id + "_exit", "verb": "door"})
			await settle()
			ok(w.area.id == q[1] and w._nearest_interact().get("id", "") == "shelter:" + s, "%s: she does not come out where she went in" % s)
	# the sun has her: she comes to in the last of them
	await area("street", "from_house", 12.0)
	w._start_dying()
	for i in 200:
		await go(0.05)
		if w.mode == "transition":
			break
	await settle()
	said = await thinks("sV_33")
	ok(w.area.id == "loft" and w.mode == "play" and said == w.tr(Text.DIALOGUE["sV_33"]), "after the sun she is in %s (%s)" % [w.area.id, w.hud._cap])
	# the marks: a drop over those who may be bitten, a star over the others
	var r = await alone("street", 11.0, 30, ["gent", "constable"], 2.0)
	var m = w.act2.city.marks
	if r != null:
		ok(m.of(r) == "drop", "over the gentleman: %s" % m.of(r))
		w.engine.set_flag("bit:gent:30")
		ok(m.of(r) == "hollow", "bitten today: %s" % m.of(r))
		m._look = 0.0
		m.tick(0.1)
		ok(m._on.has(r) and m._on[r].global_position.y > r.position.y + 1.5, "nothing over his head")
		w.mode = "dialogue"
		m.tick(0.1)
		ok(m._on.is_empty(), "the marks stay while somebody speaks")
		w.mode = "play"
	for p in Data.PEOPLE:
		if Data.PEOPLE[p].get("bite", false):
			ok(not p in ["boy", "match_girl", "match_girl_b", "paper_boy"], "%s is a child" % p)
	print("   the lids, the marks and the five beds have been gone through")

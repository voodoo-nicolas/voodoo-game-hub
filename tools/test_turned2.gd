extends SceneTree

## Headless test for Turned (3D): the tuning keys, the rules (sun, death, clock, dialogue: the same checks as tools/test_turned.gd,
## the rules are the same), then the real game: every chapter starts, saves and resumes where it was, every place has its people and
## things in reach of a free floor, and every word has its Spanish. The story itself, start to end: tools/playthrough_turned2.gd.
##   APPDATA=<empty folder> godot --headless --path . --audio-driver Dummy --script res://tools/test_turned2.gd

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const EngineScript = preload("res://scripts/games/turned2/turned2_engine.gd")
const SunClock = preload("res://scripts/games/turned2/turned2_sun_clock.gd")
const Save = preload("res://scripts/games/turned2/turned2_save.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const Journal = preload("res://scripts/games/turned2/turned2_journal.gd")
const DialogueScript = preload("res://scripts/games/turned2/turned2_dialogue.gd")
const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const Build = preload("res://scripts/games/turned2/turned2_mesh.gd")

var parts := PackedStringArray()  # -- base | first | second | gaze | resume | old | name | noon | saved | feed: only these parts (they can run at the same time); none = all
var fails := 0
var checks := 0
var game: Control
var world

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL: ", what)

func _initialize() -> void:
	_run()

func _run() -> void:
	# never on a real player's folder: it is signed in, and what a test earns would go to the live server as awards
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	for i in 3:
		await process_frame
	Prefs.test_level = 0
	parts = OS.get_cmdline_user_args()
	if _part("base"):
		_test_tuning_keys()
		_test_engine()
		_test_dialogue_runner()
		_test_light()
		_test_words()
	if parts.is_empty() or parts != PackedStringArray(["base"]):
		await _test_chapters()
	print("turned2: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)

func _part(p: String) -> bool:
	return parts.is_empty() or p in parts

func _until(cond: Callable, frames: int = 900) -> bool:
	for i in frames:
		if cond.call():
			return true
		await process_frame
	return false

## The light worked out in advance still belongs to the places as they are built now (else: python tools/turned2_light.py <place>).
func _test_light() -> void:
	var dump = load("res://tools/turned2_light_dump.gd")
	var air = load("res://scripts/games/turned2/turned2_air.gd")
	for id in load("res://scripts/games/turned2/turned2_plans.gd").OF:
		for lv in [0, 2]:
			var a: Dictionary = air.read(id, lv)
			check(a.has("l") and a.has("s") and a.has("d") and a.has("e") == (lv == 2), "light of %s at level %d" % [id, lv])
			if lv == 0 and not a.is_empty():
				check(a.mark == dump.mark(id), "%s was changed after its light was worked out: python tools/turned2_light.py %s" % [id, id])

## The hub's Spanish file has every line of the story.
func _test_words() -> void:
	var es: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/i18n/es.json"))
	es.merge(JSON.parse_string(FileAccess.get_file_as_string("res://tools/i18n/es_games.json")).turned2)      # this game's own
	var words: Array = []
	for d in [Text.DIALOGUE, Text.INNER, Text.MISSIONS, Text.SPEAKERS, Text.PLACES, Text.MAP]:
		for k in d:
			if d[k] is String:
				words.append(d[k])
	for id in Text.ITEMS:
		words += [Text.ITEMS[id]["name"], Text.ITEMS[id]["desc"]]
	for d in [Text.PRESSED, Text.CUTTINGS]:
		for k in d:
			words += [d[k]["name"], d[k]["text"]]
	for d in [Text.LOOKS, Text.VERBS, Text.JOURNAL, Text.QUESTS, Text.ERRANDS, Text.CLUES, Text.UI]:
		for k in d:
			if d[k] is String:
				words.append(d[k])
	for who in Text.NPC_LINES:
		for k in Text.NPC_LINES[who]:
			if Text.NPC_LINES[who][k] is String:
				words.append(Text.NPC_LINES[who][k])
	const SAME := ["Vellmoor", "XP"]                                   # a made-up name, the same in every language
	var gone: Array = words.filter(func(w): return str(w) != "" and not es.has(w) and not w in SAME)
	check(gone.is_empty(), "%d of %d lines have no Spanish, first: %s" % [gone.size(), words.size(), str(gone.slice(0, 3))])
	const Ways = preload("res://scripts/games/turned2/turned2_tunnels.gd")      # the two long ways: both places must mean the same spot
	for w in Ways.LINKS:
		for here in [w.a, w.b]:
			var off := Ways.link_shift(w, here)
			for q in [[w.x0, w.z0], [w.x0, w.zm], [lerpf(w.x0, w.x1, 0.4), w.zm], [lerpf(w.x0, w.x1, 0.6), w.zm], [w.x1, w.zm], [w.x1, w.z1]]:
				var p := Ways.world_of(w, q[0], q[1]) + off
				var far: bool = absf(q[1] - w.zm) < 0.1 and absf(q[0] - (w.x1 if here == w.a else w.x0)) < absf(w.x1 - w.x0) * 0.45
				check(Ways.link_past(w, here, p) == far and Ways.link_in(w, here, p), "way '%s' seen from %s at %s" % [w.name, here, str(q)])
	var pak := FileAccess.open(Mats.PAK, FileAccess.READ)
	check(pak != null and pak.get_32() == Build.LAYERS.size() * 2, "surfaces.pak has two pictures for each of the %d surfaces" % Build.LAYERS.size())

## Every chapter: she stands on a free floor, every thing to use is in reach, and Resume brings back the same place, mission and things.
func _test_chapters() -> void:
	game = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.home.play_now(game._new_game)
	check(await _until(func(): return game.world != null, 3000), "the world comes up after PLAY")
	world = game.world
	world.sync_load = true
	if _part("first"):
		_test_before_mirror()
	var all: Array = world.CHAPTERS.keys()
	for i in all.size():
		if not _part("first" if i * 2 < all.size() else "second"):
			continue
		var c: String = all[i]
		world.jump_to(c)
		var place: String = world.CHAPTERS[c][0]
		check(await _until(func(): return world.area.id == place and world.mode in ["play", "dialogue"]), "chapter %s starts in %s" % [c, place])
		for n in 4:
			await physics_frame
		check(world.area.is_free(world.player.position, 0.27), "chapter %s: she stands free" % c)
		if world.act2.roams():                                # (the story is told as far as it goes: she goes where she likes)
			check(world.engine.mission == "" and not world.side_points().is_empty(), "chapter %s: no mission, and the compass has the city's errands" % c)
		else:
			check(not world.goal_points().is_empty(), "chapter %s: the compass has a goal" % c)
			check(world.engine.mission != "", "chapter %s has a mission" % c)
		world.engine.pos = Vector2(world.player.position.x, world.player.position.z)
		world.save_game()
		var was := [world.area.id, world.engine.mission, world.engine.items.duplicate(), world.engine.flags.size()]
		var at: Vector3 = world.player.position
		check(world.resume(), "chapter %s: resumes" % c)
		check(world.area.id == was[0] and world.engine.mission == was[1] and world.engine.items == was[2] and world.engine.flags.size() >= was[3],
			"chapter %s: the same place, mission and things after Resume" % c)
		check(Vector2(at.x - world.player.position.x, at.z - world.player.position.z).length() < 0.6, "chapter %s: the same spot after Resume" % c)
	if _part("first"):
		await _test_text_size()
	if _part("gaze") or _part("resume"):
		world.jump_to("greenhouse")
		check(await _until(func(): return world.area.id == "greenhouse" and world.mode == "play"), "she is in the greenhouse")
		check(world._her_id == "you_coat", "she still wears the stranger's coat in the greenhouse (he says so)")
	if _part("gaze"):
		await _test_gaze()
	if _part("resume"):
		_test_v1_save()
		await _test_act2_resume()
		await _test_esc()
	game.set_process(false)
	world.set_process(false)
	for q in [["old", _test_old], ["name", _test_name], ["noon", _test_noon], ["saved", _test_saved], ["feed", _test_feed]]:
		if _part(q[0]):
			await q[1].call()
			print("  %s done at %d s" % [q[0], Time.get_ticks_msec() / 1000])
	world.discard = true
	game.queue_free()
	await process_frame
	Save.clear()

## Owner 2026-12-27: until she has seen herself in the mirror nothing in the house can be used but the mirror.
## And she walks unless the run button is held.
func _test_before_mirror() -> void:
	world.jump_to("bedroom")
	world.engine.flags.erase("mirror")
	world.mode = "play"
	var usable := PackedStringArray()
	for it in world.area.interacts:
		world.player.put(it.pos, 0.0)
		world.player.face(it.mark)
		for n in 3:
			world._process(1.0 / 30.0)
		var c := str(world._cand.get("id", ""))
		if c != "" and not c in usable:
			usable.append(c)
	check(usable == PackedStringArray(["mirror"]), "before the mirror only the mirror can be used: %s" % str(usable))
	check(world._run_want() == 0.0, "she walks by herself")
	Input.action_press("tn_run")
	check(world._run_want() == 1.0, "she runs while the button is held")
	Input.action_release("tn_run")
	check(world._run_want() == 0.0, "she walks again when it is let go")

func _test_text_size() -> void:
	# Options > Text size reaches the words of the game, and the clothes follow the story in a chapter jump
	var st := root.get_node("Settings")
	var size_was: int = st.text_size
	st.text_size = 0
	await process_frame
	await process_frame
	var small: int = game.hud._fs(27)
	st.text_size = 2
	await process_frame
	await process_frame
	check(game.hud._fs(27) > small * 1.3, "large text makes the words in play larger (%d, %d)" % [small, game.hud._fs(27)])
	st.text_size = size_was

# ---------------------------------------------------------------- the old man to the greenhouse (turned2_act2.gd, turned2_gaze.gd)

func _listening() -> void:
	world.jump_to("greenhouse")
	for i in 90:
		if world.mode != "play" or i < 4:
			_step()
	for i in 3:
		await physics_frame
	world.start_dialogue("hunter_meet")
	_press(12)

func _step() -> void:
	world._process(1.0 / 30.0)
	world.hud._process(1.0 / 30.0)

## A, up to n times, while somebody speaks.
func _press(n: int) -> void:
	for i in n:
		if world.mode != "dialogue":
			return
		world.hud.dialogue_skip()
		world.press_a()
		for j in 4:
			_step()

## Look at him and you hear him out; do nothing and the thirst decides. Both are for good.
func _test_gaze() -> void:
	const DT := 1.0 / 30.0
	game.set_process(false)
	world.set_process(false)
	# somebody who notices late (0.4 s) and pulls back slowly hears him out too, and it is no walk in the park
	await _listening()
	var slow = world.act2.gaze
	var late := 0.0
	var pulls := false
	var most := 0.0
	var s := 0.0
	while world.mode == "gaze" and s < 240.0:
		var back: Vector2 = slow._angles(world.act2.mouth_at()) - slow.v
		late = 0.0 if slow.on_face else late + DT
		pulls = (pulls or late > 0.4) and back.length() > 0.04
		if pulls:
			slow.turn(back.limit_length(0.9 * DT))
		if slow.asking:
			slow.press()
		if world.mode == "gaze":
			_step()
		most = maxf(most, slow.desire)
		s += DT
	check(world.engine.path == "fight", "a slow player can hear him out (%s after %.0f s, thirst up to %.2f)" % [world.engine.path, s, most])
	check(most > 0.40, "a slow player feels the thirst (up to %.2f)" % most)
	print("  slow player: %s after %.0f s, thirst up to %.2f" % [world.engine.path, s, most])
	for way in ["fight", "embrace"]:
		print("  %s begins at %d s" % [way, Time.get_ticks_msec() / 1000])
		await _listening()
		check(world.mode == "gaze", "%s: after his first words she listens" % way)
		var g = world.act2.gaze
		var t := 0.0
		while world.mode == "gaze" and t < 200.0:
			if way == "fight":
				var want: Vector2 = g._angles(world.act2.mouth_at()) - g.v
				if want.length() > 0.10:
					g.turn(want.limit_length(1.1 * DT))
				if g.asking:
					g.press()
			if world.mode == "gaze":
				_step()
			t += DT
		check(world.engine.path == way, "%s: the path is saved (%s after %.0f s)" % [way, world.engine.path, t])
		check((t > 35.0 and t < 100.0) if way == "fight" else (t > 6.0 and t < 40.0), "%s: it takes a fair time (%.0f s)" % [way, t])
		world.engine.choose_path("embrace" if way == "fight" else "fight")
		check(world.engine.path == way, "%s: the choice cannot be taken back" % way)
		_press(40)
		check(world.mode == "play" and world._ending < 0.0, "%s: the story goes on, no 'To be continued' here any more (%s)" % [way, world.mode])
		check(world.engine.mission == ("rest_of_list" if way == "fight" else "home_fed"), "%s: the next mission (%s)" % [way, world.engine.mission])
		check(("aloe" in world.engine.ingredients) == (way == "fight"), "%s: the aloe is a dose only if she took it" % way)
		check(world.engine.with_her == "witness", "%s: the man from the bar is still with her" % way)
		var e := EngineScript.new()
		e.from_dict(JSON.parse_string(JSON.stringify(world.engine.to_dict())))
		check(e.path == way and e.ingredients == world.engine.ingredients and e.with_her == "witness", "%s: the save brings it back" % way)

## A story played to the end of pack v1 (the door of the house in the vines, "To be continued"): the next pack opens that door.
func _test_v1_save() -> void:
	world.jump_to("road")
	for i in 120:                                                 # (the test moves the time by hand here)
		if not (world.area.id == "night_road" and world.mode in ["play", "dialogue"]):
			_step()
	check(world.area.id == "night_road", "v1 save: on the night road")
	var e: RefCounted = world.engine
	for f in ["walk1", "walk2", "walk3", "gate", "branch", "house", "house_reached"]:
		e.set_flag(f)
	e.add_journal("house")
	e.set_mission("priest_in")
	var door: Dictionary = world.area.interact("priest_door")
	e.pos = Vector2(door["pos"].x, door["pos"].z)
	world.player.position = Vector3(e.pos.x, world.player.position.y, e.pos.y)
	world.save_game()
	var d: Dictionary = Save.read()
	for k in ["path", "ingredients", "with_her"]:                 # pack v1 did not know these
		d["state"].erase(k)
	d.erase("dialogue")
	Save.SaveUtil.write(Save.PATH, d)
	check(world.resume(), "v1 save: a finished story of pack v1 resumes")
	check(world.area.id == "night_road" and world.mode == "play" and "priest_door" in world._way_ids(), "v1 save: at the door, and the door is marked")
	world._interact(world.area.interact("priest_door"))
	_press(12)                                                   # what she says at the door
	for i in 240:
		if not (world.area.id == "priest_house" and world.mode in ["play", "dialogue"]):
			_step()
	check(world.area.id == "priest_house" and world.mode in ["play", "dialogue"], "v1 save: the door leads into the new part (%s, %s)" % [world.area.id, world.mode])

# ---------------------------------------------------------------- phase 2: both roads after the greenhouse (turned2_act3.gd, turned2_feed.gd)

## Runs the world by hand until something is so (or the seconds are over).
func _wait(cond: Callable, seconds: float = 20.0) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		_step()
		t += 1.0 / 30.0
		if world.mode == "transition":
			await process_frame
	return cond.call()

func _go(place: String, spawn: String) -> void:
	world._go_area(place, spawn, false)
	await _wait(func(): return world.area.id == place and world.mode in ["play", "dialogue"], 12.0)

func _start(chapter: String) -> void:
	world.jump_to(chapter)
	await _wait(func(): return world.area.id == world.CHAPTERS[chapter][0] and world.mode in ["play", "dialogue"], 12.0)

## Everything of a scene, to its end.
func _hear(scene: String) -> void:
	check(world.mode == "dialogue" and world.dlg.scene_id == scene, "%s is being said (%s %s)" % [scene, world.mode, world.dlg.scene_id if world.mode == "dialogue" else ""])
	var n := 0
	while world.mode == "dialogue" and world.dlg.scene_id == scene and n < 120:
		n += 1
		_press(1)
		if world._card_open():
			world.press_a()

func _npc_ids() -> Array:
	return world._npcs.filter(func(m): return is_instance_valid(m) and not m.is_queued_for_deletion()).map(func(m): return m.id)

func _test_old() -> void:
	var e: RefCounted = world.engine
	# a story that ended after the greenhouse in pack v2 or v3 goes on, wherever it was saved
	for way in ["fight", "embrace"]:
		for place in [["house", "from_street"], ["street", "from_greenhouse"], ["greenhouse", "door"]]:
			world.jump_to("greenhouse")
			await _wait(func(): return world.area.id == "greenhouse" and world.mode == "play", 12.0)
			e = world.engine
			for f in ["gh1", "gh2", "gh3", "met_hunter", "tbc_said"]:
				e.set_flag(f)
			e.choose_path(way)
			if way == "fight":
				e.take_ingredient("aloe")
			e.set_mission("rest_of_list" if way == "fight" else "home_fed")
			await _go(place[0], place[1])
			e.clear_flag("home_talk")                            # (pack v3 had nothing to say there: the save without the scene that has just begun)
			world.save_game()
			var d: Dictionary = Save.read()
			check(d["state"].mission == e.mission, "old %s save in %s: written" % [way, place[0]])
			d.erase("dialogue")
			Save.SaveUtil.write(Save.PATH, d)
			check(world.resume(), "old %s save in %s: resumes" % [way, place[0]])
			e = world.engine
			check(e.path == way, "old %s save in %s: the same road" % [way, place[0]])
			await _wait(func(): return world.mode in ["play", "dialogue"], 8.0)
			if way == "embrace" and place[0] == "house":
				check(await _wait(func(): return world.mode == "dialogue", 6.0), "old embrace save in the house: he speaks to her (mission '%s', caption '%s', waiting %s)" % [e.mission, world.hud.caption_text(), str(world.act2._say)])
				_hear("home_talk")
				check(e.mission == "noon" or world.mode == "transition", "old embrace save in the house: the day after")
				check(e.with_her == "", "old embrace save in the house: from now on he stays at home")
			else:
				check(not world.act2.ways().is_empty() or not world.act2.further().is_empty(), "old %s save in %s: something shows the way" % [way, place[0]])
				if way == "fight" and place[0] == "house":
					world._interact(world.area.interact("front_door"))
					await _wait(func(): return world.area.id == "street" and world.mode == "play", 12.0)
					world.player.put(Vector3(40.0, world.area.ground(Vector3(40, 0, 0)), 0.0), 0.0)
					check(await _wait(func(): return world.mode == "dialogue", 30.0), "old fight save: the light in the shop is seen from her street")
					_hear("street_light")
					check(e.mission == "healer", "old fight save: on to the healer (%s)" % e.mission)

func _test_name() -> void:
	var e: RefCounted = world.engine
	# the name: two letters here, two there, in any order; only with all six does she say it
	for order in [["old_stone", "portrait_back"], ["portrait_back", "old_stone"]]:
		await _start("name")
		e = world.engine
		check(world.act2.known_letters() == [0, 5], "the tree gave the first letter and the last (%s)" % str(world.act2.known_letters()))
		for q in order:
			if q == "portrait_back":
				await _go("house", "from_street")
			elif world.area.id != "street":
				await _go("street", "from_house")
			world.start_dialogue(q)
			_hear(q)
			if q == order[0]:
				check(world.act2.known_letters() == ([0, 1, 2, 5] if q == "old_stone" else [0, 3, 4, 5]), "%s first: its two letters (%s)" % [q, str(world.act2.known_letters())])
				check(not e.has_flag("lilith"), "%s first: no name yet" % q)
		check(await _wait(func(): return world.mode == "dialogue", 12.0), "%s, then %s: she says the name" % order)
		_hear("lilith")
		check(e.mission == "lock_door", "the name is known: home, and the door locked (%s)" % e.mission)

func _test_noon() -> void:
	var e: RefCounted = world.engine
	# the sun on the other road: nothing while she is full, and never more than 3 a second
	e = EngineScript.new()
	e.choose_path("embrace")
	e.blood = e.max_blood
	check(e.sun_dps() == 0.0, "embrace: full of blood, the sun does nothing (%.2f)" % e.sun_dps())
	e.blood = e.max_blood * 0.5
	check(e.sun_dps() == 0.0, "embrace: half full, still nothing")
	e.blood = 0.0
	check(absf(e.sun_dps() - T.f("hunger.sun_dps")) < 0.01, "embrace: empty, %.1f a second (%.2f)" % [T.f("hunger.sun_dps"), e.sun_dps()])
	# noon: the blood goes down by itself, and with half of it the day is over
	await _start("noon")
	e = world.engine
	_hear("noon")
	var him = world.act2.who("witness")
	await _wait(func(): return him.position.distance_to(world.area.spots["noon_landing"][0]) < 0.4, 12.0)
	check(him.position.distance_to(world.area.spots["noon_landing"][0]) < 0.4, "noon: he goes out of her doorway (%s)" % str(him.position))
	await _go("street", "from_house")
	world.player.put(Vector3(95.0, world.area.ground(Vector3(95, 0, 3)), 3.0), 0.0)
	var from: float = e.blood
	await _wait(func(): return false, 6.0)
	check(e.blood < from - 2.0 and e.hp >= e.max_hp - 0.1, "noon: blood goes down, health does not (%.0f to %.0f, health %.0f)" % [from, e.blood, e.hp])
	var t0 := 0.0
	while e.mission == "noon" and t0 < 120.0:
		_step()
		t0 += 1.0 / 30.0
	check(e.mission == "shade_home" and t0 > 20.0 and t0 < 110.0, "noon: after a walk of %.0f s she has to go home (%s)" % [t0 + 6.0, e.mission])
	check(e.hp > e.max_hp * 0.5, "noon: and there is time for it (health %.0f)" % e.hp)
	for i in 600:                                                # she dawdles for 20 s
		_step()
	check(e.blood >= e.max_blood * T.f("hunger.low_frac") - 1.0, "noon: the blood stops at the last quarter (%.0f)" % e.blood)

func _test_saved() -> void:
	# saved in the middle of each scene of phase 2: the same line and the same people after Resume
	for q in [["midnight", "apothecary", "from_street", "healer", 9], ["midnight", "apothecary", "from_street", "healer", 19], ["church", "church", "door", "clerk", 3], ["name", "house", "from_street", "portrait_back", 3],
			["walk_home", "house", "from_street", "home_talk", 4], ["visit", "house", "from_street", "visit", 3], ["visit", "house", "from_street", "visit", 10], ["lesson", "street", "lesson", "lesson", 1]]:
		await _start(q[0])
		if world.area.id != q[1]:
			await _go(q[1], q[2])
		await _wait(func(): return world.mode == "dialogue", 1.5)
		if world.mode == "play":
			world.start_dialogue(q[3])
		var n := 0
		while n < int(q[4]) and world.mode == "dialogue":
			n += 1
			_press(1)
			if world._card_open():
				world.press_a()
		var line: String = world.dlg.node_id
		check(world.mode == "dialogue" and world.dlg.scene_id == q[3], "%s: still talking after %d lines (%s)" % [q[3], n, world.mode])
		world.save_game()
		var npcs := _npc_ids()
		check(world.resume(), "%s: resumes at line %s" % [q[3], line])
		check(world.mode == "dialogue" and world.dlg.scene_id == q[3] and world.dlg.node_id == line, "%s: the same line after Resume (%s, %s)" % [q[3], line, world.dlg.node_id])
		var again := _npc_ids()
		for id in npcs:
			check(id in again, "%s, line %s: %s is there again after Resume (%s)" % [q[3], line, id, str(again)])

## The man on the bench: she can be seen; torn away in time he lives, too late he does not, and that is for good.
func _test_feed() -> void:
	const DT := 1.0 / 30.0
	for way in ["seen", "late", "slow", "arrows", "button"]:
		await _start("lesson")
		var e: RefCounted = world.engine
		await _wait(func(): return world.mode == "dialogue", 6.0)
		_hear("lesson")
		check(e.has_button("b"), "lesson: she can sneak")
		var l = world.act2.who("lamplighter")
		var s = world.act2.who("sleeper")
		check(l != null and s != null, "lesson: the lamplighter and the sleeping man are there")
		world.player.put(Vector3(98.2, 0, 0.1), PI * 0.5)
		e.sneaking = false
		check(world.act2.mute(s), "lesson: nothing to do for somebody who walks up to him")
		e.sneaking = true
		check(not world.act2.mute(s), "lesson: from behind, and quietly, she can")
		if way == "seen":
			l.put(Vector3(99.5, 0, -5.0), atan2(-1.3, 5.0))
			check(world.act2.watched(), "seen: the lamplighter looks this way")
			world.act2.talk(s)
			_hear("lesson_seen")
			check(e.has_flag("lesson_wary") and not e.has_flag("first_lives") and not e.has_flag("first_dies"), "seen: he shouts, and nothing has happened")
			check(world.act2.mute(s), "seen: not now")
			world.player.put(Vector3(76.0, 0, 0.1), PI * 0.5)
			await _wait(func(): return not e.has_flag("lesson_wary"), 6.0)
			check(not e.has_flag("lesson_wary"), "seen: from far enough away it is forgotten, she can try again")
			continue
		l.put(Vector3(109.5, 0, 5.4), PI * 0.5)
		check(not world.act2.watched(), "%s: nobody looks" % way)
		e.blood = e.max_blood * 0.4
		world.act2.talk(s)
		check(world.mode == "feed", "%s: she feeds (%s)" % [way, world.mode])
		var g = world.act2.feed
		var t := 0.0
		while world.mode == "feed" and t < 40.0:
			if way == "slow" and t > 6.0:                         # somebody who needs a while, and turns slowly
				g.turn(Vector2(0.9, 0.5).normalized() * 1.0 * DT)
			if way == "arrows":
				g.turn(Vector2(-1.2, 0.3) * DT)
			if way == "button" and int(t * 30.0) % 8 == 0:
				g.press()
			if world.mode == "feed":
				_step()
			t += DT
		var lives: bool = way != "late"
		print("  %s: %s after %.1f s" % [way, world.dlg.scene_id, t])
		check(world.mode == "dialogue" and world.dlg.scene_id == ("fed_lives" if lives else "fed_dies"), "%s: %s (%s after %.1f s)" % [way, "he lives" if lives else "too late", world.dlg.scene_id, t])
		check(t > (3.0 if lives else 9.0) and t < 16.0, "%s: a fair time (%.1f s)" % [way, t])
		check(e.blood > e.max_blood * 0.6, "%s: she has fed (%.0f)" % [way, e.blood])
		var scene: String = world.dlg.scene_id
		world.save_game()
		check(world.resume() and world.mode == "dialogue" and world.dlg.scene_id == scene, "%s: it stays so after Resume" % way)
		e = world.engine
		_hear(scene)
		check(e.has_flag("first_lives") == lives and e.has_flag("first_dies") != lives, "%s: the game remembers it" % way)
		check(await _wait(func(): return world.area.id == "house" and world.mode == "dialogue", 14.0), "%s: home afterwards" % way)
		_hear("lesson_home")
		check(world.mode == "ending" or world._ending >= 0.0, "%s: 'To be continued'" % way)
		await _wait(func(): return world.mode == "play", 20.0)
		check(world.mode == "play" and e.has_flag("part2_over"), "%s: and she can walk about her house" % way)

## Saved in the middle of each new scene: Resume comes back to the same line, with the same people there.
func _test_act2_resume() -> void:
	for q in [["priest", "old_man", 9], ["priest", "old_man", 14], ["list", "shop_list", 12], ["garlic", "home_garlic", 9], ["garlic", "home_garlic_eat", 5], ["greenhouse", "hunter_meet", 2]]:
		world.jump_to(q[0])
		var there: String = world.CHAPTERS[q[0]][0]
		for i in 120:
			if not (world.area.id == there and world.mode in ["play", "dialogue"]):
				_step()
		if q[1] == "home_garlic_eat":                         # (out of the bag: he has given it to her before)
			while world.mode == "dialogue":
				_press(1)
			check(world.engine.has_item("garlic") and world.engine.mission == "eat_garlic", "the garlic is in her bag, and nothing else has happened")
			world._touch("front_door")
			check(not world.act2.interact("front_door") and world.engine.has_item("garlic"), "she does not leave before she has eaten it")
			world.use_item("garlic")
		elif world.mode == "play":
			world.start_dialogue(q[1])
		var n := 0
		while n < int(q[2]) and world.mode == "dialogue":
			n += 1
			_press(1)
			if world._card_open():
				world.press_a()
		var line: String = world.dlg.node_id
		check(world.mode == "dialogue" and world.dlg.scene_id == q[1], "%s: still talking after %d lines" % [q[1], n])
		world.save_game()
		var npcs: Array = world._npcs.filter(func(m): return is_instance_valid(m) and not m.is_queued_for_deletion()).map(func(m): return m.id)
		check(world.resume(), "%s: resumes at line %s" % [q[1], line])
		check(world.mode == "dialogue" and world.dlg.scene_id == q[1] and world.dlg.node_id == line, "%s: the same line after Resume (%s, %s)" % [q[1], line, world.dlg.node_id])
		var again: Array = world._npcs.filter(func(m): return is_instance_valid(m) and not m.is_queued_for_deletion()).map(func(m): return m.id)
		for id in npcs:
			check(id in again or id == "shopkeeper", "%s: %s is there again after Resume" % [q[1], id])
		print("  %s %d checked at %d s" % [q[1], q[2], Time.get_ticks_msec() / 1000])
	game.set_process(true)
	world.set_process(true)

# ---------------------------------------------------------------- the rules (as in tools/test_turned.gd)

## One Esc = one step (2026-12-26): the app's Settings also turns an Esc nobody used into Android's "back", which closed
## the pause menu again in the same press. Sent through the whole window, as a real key.
func _esc() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = down
		root.push_input(e)
	for i in 4:
		await process_frame

func _test_esc() -> void:
	var menu: Control = game.home.pause_overlay
	check(not menu.visible and not game.world.kit_up, "she is in play before the Esc checks")
	await _esc()
	check(menu.visible, "Esc in play opens the pause menu, and it stays open")
	await _esc()
	check(not menu.visible, "Esc on the pause menu goes back to the game")
	var had: bool = game.world.hud._rv_target["menu"]
	game.world.hud._rv_target["menu"] = true
	game.world.hud.open_menu()
	check(game.world.hud.menu_open, "the notebook opens")
	await _esc()
	check(not game.world.hud.menu_open and not menu.visible, "Esc closes the notebook and nothing else")
	game.world.hud._rv_target["menu"] = had

func _test_tuning_keys() -> void:
	var rx := RegEx.new()
	rx.compile("T\\.(?:f|b|v|arr|color|m)\\(\"([a-z_.]+)\"")
	var rx_ui := RegEx.new()
	rx_ui.compile("_ui\\(\"([a-z_]+)\"")
	var seen := {}
	var dir := DirAccess.open("res://scripts/games/turned2")
	for file in dir.get_files():
		if not file.ends_with(".gd") or file.ends_with("_i18n.gd"):
			continue
		var src := FileAccess.get_file_as_string("res://scripts/games/turned2/" + file)
		for m in rx.search_all(src):
			if not m.get_string(1).ends_with("."):   # a prefix joined with a variable (turned_hud.gd _ui)
				seen[m.get_string(1)] = file
		for m in rx_ui.search_all(src):
			seen["ui." + m.get_string(1)] = file
	check(seen.size() > 40, "found the tuning keys the code uses (%d)" % seen.size())
	for k in seen:
		var found: Variant = T.v(k)
		check(found != null, "tuning.json has %s (used in %s)" % [k, seen[k]])

func _test_engine() -> void:
	var e: EngineScript = EngineScript.new()
	check(is_equal_approx(e.hp, T.f("stats.max_hp")), "starts at full Health")
	check(is_equal_approx(e.sun_dps(), 1.0), "Day 1 sun is 1 HP/s")
	e.tick_health(2.0, true, 1.0)
	check(is_equal_approx(e.hp, T.f("stats.max_hp") - 2.0), "2 s in the sun costs 2 HP")
	e.tick_health(T.f("sun.regen_delay_s") + 0.01, false, 1.0)
	var hp_before := e.hp
	e.tick_health(2.0, false, 1.0)
	check(e.hp > hp_before, "Health regenerates in shade after the delay")
	e.tick_health(5.0, true, 0.0)
	check(e.hp >= hp_before, "no damage when the sun is down")
	e.day = 2
	check(is_equal_approx(e.sun_dps(), 4.0), "Day 2 sun is 4 HP/s")
	e.day = 3
	check(is_equal_approx(e.sun_dps(), 10.0), "Day 3 sun is 10 HP/s")
	e.day = 1
	e.hp = 0.5
	var died := e.tick_health(1.0, true, 1.0)
	check(died and e.hp == 0.0, "Health 0 reports death")
	e.blood = 80.0
	e.apply_death()
	check(is_equal_approx(e.hp, T.f("stats.max_hp") * 0.5), "death gives back half the Health")
	check(is_equal_approx(e.blood, 60.0), "death costs a quarter of the Blood (80 -> 60)")
	check(e.deaths == 1, "deaths counted")
	check(not e.toggle_sneak() and not e.sneaking, "B does nothing until it is unlocked")
	e.unlock_button("b")
	check(e.toggle_sneak() and e.speed() < T.f("player.walk_speed"), "Sneak is slower")
	check(e.detect_radius_m() < T.f("sneak.detect_radius_m"), "Sneak shrinks the detection radius")
	var back: EngineScript = EngineScript.new()
	back.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	check(back.buttons == e.buttons and back.deaths == 1 and back.sneaking, "state survives a JSON round trip")
	var c: SunClock = SunClock.new()
	check(is_equal_approx(c.intensity(), 1.0), "the clock starts at full sun")
	check(is_equal_approx(c.hour, 7.0) and c.day == 1 and c.hour_text() == "07:00", "Friday starts at dawn, 07:00, day 1")
	check(not T.b("sun.freeze_clock"), "the clock runs")
	c.hour = 12.0
	check(is_equal_approx(c.intensity(), 1.0) and c.moon_level() == 0.0, "noon: full sun, no moon")
	c.hour = 17.5
	check(c.intensity() > 0.0 and c.intensity() < 1.0 and c.moon_level() == 0.0, "17:30: the sun is fading, the moon is not up")
	c.hour = 18.5
	check(c.intensity() == 0.0 and not c.is_day() and c.moon_level() == 0.0 and is_equal_approx(c.night(), 1.0), "18:30: sunset is over, moonrise starts at zero")
	c.hour = 21.0
	check(c.intensity() == 0.0 and is_equal_approx(c.moon_level(), 1.0), "21:00: dark, the moon is high")
	c.hour = 2.0
	check(is_equal_approx(c.moon_level(), 1.0) and c.moon_progress() > 0.5, "02:00: the moon is still up, past the middle of its way")
	c.hour = 5.75
	check(c.moon_level() == 0.0 and c.intensity() == 0.0, "05:45: the moon has set and it is still dark")
	c.hour = 6.5
	check(c.intensity() > 0.0 and c.intensity() < 1.0, "06:30: dawn")
	c.hour = 23.5
	c.advance_hours(1.0)
	check(c.day == 2 and is_equal_approx(c.hour, 0.5), "past midnight it is the next day")
	c.skip_to(7.0)
	check(c.day == 2 and is_equal_approx(c.hour, 7.0), "skip_to a later time stays on the same day")
	c.skip_to(6.0)
	check(c.day == 3 and is_equal_approx(c.hour, 6.0), "skip_to an earlier time goes to tomorrow")
	var c2: SunClock = SunClock.new()
	c2.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(c2.day == 3 and is_equal_approx(c2.hour, 6.0), "the clock survives a JSON round trip")

const FIXTURE := {
	"t": {
		"start": "a",
		"nodes": {
			"a": {"speaker": "watcher", "text": "dev_hello", "next": "b"},
			"b": {"type": "do", "effects": ["item:+matches", "flag:f1", "journal:neck", "mission:find_out", "hour:21.5", "sfx:door"], "next": "c"},
			"c": {"type": "branch", "if": ["item:matches", "flag:f1", "!flag:nope"], "then": "d", "else": "z"},
			"d": {"type": "choice", "text": "dev_ask", "options": [
				{"text": "dev_opt_take", "if": ["!item:matches"], "next": "z"},
				{"text": "dev_opt_have", "if": ["item:matches", "journal:neck", "mission:find_out"], "effects": ["flag:chose_have", "item:-matches"], "next": "e"},
				{"text": "dev_opt_look", "effects": ["unflag:f1"], "next": "e"}]},
			"e": {"speaker": "", "text": "dev_quiet", "if": ["flag:never"], "next": "f"},
			"f": {"speaker": "", "text": "dev_end", "if": ["hour>=21", "day>=1", "hour<23"]},
			"z": {"type": "end", "effects": ["flag:ended_bad"]},
		},
	},
}

func _test_dialogue_runner() -> void:
	var e: EngineScript = EngineScript.new()
	var clk: SunClock = SunClock.new()
	clk.hour = 22.0
	check(DialogueScript.validate(DialogueScript.shipped()).is_empty(), "the shipped dialogue scenes are valid: %s" % str(DialogueScript.validate(DialogueScript.shipped())))
	check(DialogueScript.validate(FIXTURE).is_empty(), "the test scene is valid: %s" % str(DialogueScript.validate(FIXTURE)))
	for text_id in Text.DIALOGUE:
		check(str(Text.DIALOGUE[text_id]) != "", "dialogue text %s is not empty" % text_id)
	# items and flags in the engine
	check(not e.has_item("matches") and e.add_item("matches") and not e.add_item("matches") and e.has_item("matches"), "items: add once, no duplicates")
	check(e.remove_item("matches") and not e.remove_item("matches"), "items: remove once")
	e.add_item("watch")
	e.set_flag("x")
	e.clear_flag("x")
	check(not e.has_flag("x"), "a flag can be cleared")
	var back: EngineScript = EngineScript.new()
	back.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	check(back.items == ["watch"], "items survive a JSON round trip")
	for id in Text.ITEMS:
		check(Text.ITEMS[id].has("name") and Text.ITEMS[id].has("desc"), "item %s has a name and a description" % id)
	var eb: EngineScript = EngineScript.new()
	check(Journal.item_desc("watch", eb).contains("ticks"), "the watch ticks until it breaks")
	eb.set_flag("watch_broken")
	check(Journal.item_desc("watch", eb).contains("stopped"), "a broken watch has its own description")
	e = EngineScript.new()
	# a whole scene
	var d: DialogueScript = DialogueScript.new(FIXTURE)
	d.engine = e
	d.clock = clk
	check(not d.start("nope") and not d.active, "an unknown scene does not start")
	check(d.start("t") and d.active and d.node_id == "a", "the scene starts on its first line")
	var v := d.view()
	check(v["kind"] == "line" and v["speaker"] == "watcher" and v["speaker_name"] == Text.SPEAKERS["watcher"] and v["text"] == Text.DIALOGUE["dev_hello"], "a line shows its speaker and text")
	d.advance()
	check(e.has_item("matches") and e.has_flag("f1") and e.journal.has("neck") and e.mission == "find_out", "the do node applied its effects")
	check(d.take_events() == ["hour:21.5", "sfx:door"] and d.take_events().is_empty(), "effects for the world are handed over once, in order")
	check(d.node_id == "d" and d.view()["kind"] == "choice", "the branch took its 'then' path to the choice")
	check(d.view()["text"] == Text.DIALOGUE["dev_ask"] and d.view()["options"].size() == 2, "options whose condition fails are hidden (2 of 3 shown)")
	check(d.view()["options"][0] == Text.DIALOGUE["dev_opt_have"], "the first shown option is the one whose conditions hold")
	d.move(1)
	check(d.selected == 1, "down moves the highlight")
	d.move(1)
	check(d.selected == 0, "the highlight wraps")
	d.advance()
	check(e.has_flag("chose_have") and not e.has_item("matches"), "A takes the highlighted option and applies its effects")
	check(d.node_id == "f", "a line whose 'if' fails is skipped (e -> f)")
	d.clock.hour = 22.0
	check(d.holds(["hour>=21", "hour<23", "day>=1"]) and not d.holds(["hour<21"]), "clock conditions work")
	var saved := d.to_dict()
	var d2: DialogueScript = DialogueScript.new(FIXTURE)
	d2.engine = e
	d2.from_dict(JSON.parse_string(JSON.stringify(saved)))
	check(d2.active and d2.node_id == "f", "a scene resumes where it was saved")
	d.advance()
	check(not d.active and d.view().is_empty() and d.to_dict().is_empty(), "a node with no next ends the scene")
	d2.from_dict({"scene": "gone", "node": "x"})
	check(not d2.active, "a saved scene that no longer exists is dropped")
	# an end node applies its effects and stops the scene
	var e3: EngineScript = EngineScript.new()
	var d4: DialogueScript = DialogueScript.new({"u": {"start": "c", "nodes": {"c": {"type": "branch", "if": ["item:matches"], "then": "a", "else": "z"}, "a": {"text": "dev_end"}, "z": {"type": "end", "effects": ["flag:ended_bad"]}}}})
	d4.engine = e3
	d4.start("u")
	check(not d4.active and e3.has_flag("ended_bad"), "an end node applies its effects and stops the scene")
	# missing text is marked TODO, and the validator says so
	var missing := {"m": {"start": "a", "nodes": {"a": {"speaker": "ghost", "text": "no_such_text", "if": ["bogus:1"], "effects": ["explode"], "next": "q"}}}}
	var errs := DialogueScript.validate(missing)
	check(errs.size() == 5, "the validator finds the unknown text, speaker, condition, effect and target (%d: %s)" % [errs.size(), str(errs)])
	var d5: DialogueScript = DialogueScript.new({"m": {"start": "a", "nodes": {"a": {"text": "no_such_text"}}}})
	d5.start("m")
	check(d5.view()["text"] == "TODO no_such_text", "missing text shows as TODO <id>")
	check(DialogueScript.validate({"m": {"start": "a", "nodes": {"a": {"type": "choice", "options": []}}}}).size() >= 1, "a choice with no options is an error")
	var loop := {"l": {"start": "a", "nodes": {"a": {"type": "do", "next": "b"}, "b": {"type": "do", "next": "a"}}}}
	var d6: DialogueScript = DialogueScript.new(loop)
	d6.start("l")
	check(not d6.active, "a loop of silent nodes ends instead of hanging")


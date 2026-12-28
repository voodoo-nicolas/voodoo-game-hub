extends "res://tools/test_turned2.gd"

## Headless test for Turned (3D), the city and phase 3 (turned2_city.gd, turned2_act4.gd): the market's gate and people, the five errands,
## every find, the notebook's page, the cab, the bed, and phase 3 on both roads with a Resume in the middle of every scene.
##   -- errands | finds | roam | fight | embrace | resume3: only these parts (they can run at the same time); none = all
##   APPDATA=<empty folder> godot --headless --path . --audio-driver Dummy --script res://tools/test_turned2_city.gd

const City = preload("res://scripts/games/turned2/turned2_city.gd")

func _part(p: String) -> bool:
	return parts.is_empty() or p in parts

func _test_chapters() -> void:
	game = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.home.play_now(game._new_game)
	check(await _until(func(): return game.world != null, 3000), "the world comes up after PLAY")
	world = game.world
	world.sync_load = true
	game.set_process(false)
	world.set_process(false)
	for q in [["errands", _test_errands], ["finds", _test_finds], ["roam", _test_roam], ["fight", _test_fight], ["embrace", _test_embrace], ["resume3", _test_resume3]]:
		if _part(q[0]):
			await q[1].call()
			print("  %s done at %d s" % [q[0], Time.get_ticks_msec() / 1000])
	world.discard = true
	game.queue_free()
	await process_frame
	Save.clear()

func _some(seconds: float) -> void:
	await _wait(func(): return false, seconds)

## She stands before somebody or something, looks at it, and presses A: what is offered must be this.
func _use(id: String, at := Vector3.INF) -> bool:
	var p := at
	var look := at
	if id.begins_with("npc:"):
		var w = world.speaker(id.substr(4))
		if w == null:
			check(false, "%s is there (%s)" % [id, str(_npc_ids())])
			return false
		look = w.position
		p = Vector3.INF
		for i in 24:                                               # a free floor in front of them, else beside them
			var a: float = w.rotation.y + (i % 2 * 2 - 1) * ceilf(i / 2.0) * PI / 12.0
			var q: Vector3 = w.position + Vector3(sin(a), 0, cos(a)) * 1.15
			if world.area.is_free(q, 0.26):
				p = q
				break
		if p == Vector3.INF:
			check(false, "%s can be reached" % id)
			return false
	else:
		var it: Dictionary = world.area.interact(id)
		if it.is_empty():
			check(false, "%s is in this place" % id)
			return false
		look = it.mark
		p = Vector3.INF
		for i in 32:
			var a := i * PI / 8.0
			var q: Vector3 = it.pos + Vector3(sin(a), 0, cos(a)) * (0.0 if i == 0 else (0.35 if i < 17 else 0.75)) * float(it.r)
			if world.area.is_free(q, 0.26):
				p = q
				break
		if p == Vector3.INF:
			check(false, "%s can be reached" % id)
			return false
	p.y = world.area.ground(p)
	world.player.put(p, 0.0)
	world.player.face(look)
	await physics_frame
	for i in 10:                                                   # (whoever was too far off to be seen comes back every quarter of a second)
		_step()
	var got := str(world._cand.get("id", ""))
	check(got == id, "%s is what A offers there (%s, mode %s)" % [id, got, world.mode])
	if got != id:
		return false
	world.press_a()
	_step()
	return true

func _market(hour: float) -> void:
	await _start("roam")
	world.clock.hour = hour
	await _go("street", "market")
	await _some(0.6)

# ---------------------------------------------------------------- the errands

func _test_errands() -> void:
	# the gate: open on Friday until she is followed, shut after that, open again from phase 3 on
	await _start("street")
	check(world.act2.city.open() and world.area.things["market_open"].visible and not world.area.things["market_shut"].visible, "Friday: the market is open")
	await _start("midnight")
	check(not world.act2.city.open() and world.area.things["market_shut"].visible, "after the pub: the market is shut")
	if await _use("market_gate"):
		check(world.hud.caption_busy(), "... and she says so")
	await _market(17.0)
	var e = world.engine
	var ids := _npc_ids()
	for id in ["grinder", "flowers", "cabman", "boy", "dealer", "mk_baker", "mk_books", "paper_boy", "reader"]:
		check(id in ids, "%s is on the market (%s)" % [id, str(ids)])
	# the letters
	check(await _use("notice_board"), "the notice board")
	_hear("q_letters")
	check(e.quest("letters") == "go", "letters: she has them")
	check(world.act2.city.points().size() == 1, "letters: a silver mark on the compass")
	for q in [["npc:grinder", "q_letter_grinder"], ["npc:flowers", "q_letter_flowers"], ["tower_door", "q_letter_tower"]]:
		await _use(q[0])
		_hear(q[1])
	check(e.quest("letters") == "done", "letters: done (%s)" % e.quest("letters"))
	# the organ
	await _use("npc:grinder")
	_hear("q_organ")
	for l in City.LEAVES:
		check(world.act2.city._nodes.has(l), "leaf %s lies there" % l)
		await _use(l)
		check(e.has_flag(l), "leaf %s is hers" % l)
	check(e.quest("organ") == "then", "organ: all three leaves")
	await _use("npc:grinder")
	_hear("q_organ_back")
	check(e.quest("organ") == "done" and (e.has_flag("tune_waves") or e.has_flag("tune_lullaby")), "organ: done, with a tune")
	# Duke
	await _use("npc:boy")
	_hear("q_duke")
	check(e.quest("duke") == "go", "duke: she looks for him")
	await _use("duke")
	_hear("q_duke_found")
	check(e.quest("duke") == "then" and world.act2.city._duke.follow, "duke: he comes along")
	await _some(2.0)
	await _go("house", "from_street")
	await _go("street", "from_house")
	await _some(1.0)
	check(world.act2.city.duke_near(), "duke: he has waited at her door")
	var at: Vector3 = world.area.spots["by_pump"][0]
	world.player.put(at + Vector3(-1.5, 0, 1.2), 0.0)
	world.act2.city._duke.node.position = at + Vector3(-3, 0, 1)
	await _some(5.0)
	check("boy" in _npc_ids(), "duke: the boy is by the pump")
	await _use("npc:boy")
	_hear("q_duke_home")
	check(e.quest("duke") == "done" and "flower:daisy" in e.found, "duke: home, and a daisy for her")
	# flour, both ways
	for way in [0, 1]:
		await _market(17.0)
		e = world.engine
		await _use("npc:dealer")
		_hear("q_flour")
		check(e.quest("flour") == "go" and not world.speaker("thief").visible, "flour: nobody at the sacks by day")
		world.clock.hour = 21.0
		await _some(10.0)
		await _go("street", "market")
		check(world.speaker("thief") != null and world.act2.city._on_duty("thief"), "flour: somebody at the sacks after dark")
		world.player.put(world.area.spots["flour_boy"][0] + Vector3(-1.6, 0, 1.0), 0.0)
		await _some(0.6)
		await _use("npc:thief")
		check(world.dlg.scene_id == "q_flour_boy", "flour: she catches him")
		var n := 0
		while world.mode == "dialogue" and n < 60:
			n += 1
			if str(world.dlg.view().get("kind", "")) == "choice":
				world.hud.dialogue_skip()
				world._on_dialogue_option(way)
				_step()
			else:
				_press(1)
		check(e.quest("flour") == ("then" if way == 0 else "done"), "flour, way %d: %s" % [way, e.quest("flour")])
		await _some(1.0)
		if way == 0:
			world.player.put(world.area.spots["grain_dealer"][0] + Vector3(-1.8, 0, 0.4), 0.0)
			await _some(10.0)
			check(world.speaker("dealer").visible, "flour: the dealer waits for her")
			await _use("npc:dealer")
			_hear("q_flour_dealer")
			check(e.quest("flour") == "done", "flour: done (%s)" % e.quest("flour"))
	# the lamps
	await _market(21.5)
	e = world.engine
	check(world.speaker("lamplighter") != null and world.speaker("lamplighter").position.x < -10.0, "lamps: he is on the market after dark")
	world.player.put(world.area.spots["mk_lamplighter"][0] + Vector3(1.4, 0, 1.4), 0.0)
	await _some(0.6)
	await _use("npc:lamplighter")
	_hear("q_lamps")
	check(e.quest("lamps") == "go", "lamps: she has his pole")
	for l in ["lamp_shops", "lamp_cabs"]:
		await _use(l)
		check(e.has_flag(l) and world.look.burning.has(l) and world.area.things[l].visible, "%s burns" % l)
	world.player.put(world.area.spots["bench_quay"][0] + Vector3(-1.6, 0, -1.6), 0.0)
	await _some(0.6)
	check(world.speaker("bench_man") != null and world.speaker("bench_man").visible, "lamps: a man sleeps under the third")
	await _use("lamp_quay")
	_hear("q_lamp_quay")
	check(e.quest("lamps") == "then", "lamps: all three seen to (%s)" % e.quest("lamps"))
	await _some(1.0)
	await _use("npc:lamplighter")
	_hear("q_lamps_back")
	check(e.quest_done("lamps"), "lamps: done (%s)" % e.quest("lamps"))
	# all of it survives a Resume, and stands in the notebook
	world.save_game()
	check(world.resume(), "resume with the lamps lit")
	check(world.look.burning.size() == 2 + int(world.engine.has_flag("lamp_quay")), "the lamps still burn after Resume (%s)" % str(world.look.burning))
	world.hud.set_revealed("menu", true)
	world.hud.open_menu("city")
	var j = world.hud._journal
	check(j._city and j._other.visible, "the notebook opens on the city's page")
	j.show_city(-1)
	check(not j._city, "and turns back to the story")
	world.hud.close_menu()

# ---------------------------------------------------------------- the finds

func _test_finds() -> void:
	check(Text.PRESSED.size() == 12 and Text.CUTTINGS.size() == 8, "twelve flowers and eight cuttings have their words")
	var flowers := 0
	var cuttings := 0
	var cats := 0
	await _start("roam")
	var e = world.engine
	for place in [["street", "market"], ["harbor", "from_city"]]:
		await _go(place[0], place[1])
		world.act2.city._cats.map(func(c): c.say = 999.0)
		for it in world.area.extra.duplicate():
			var id: String = it.id
			if not (id.begins_with("flower:") or id.begins_with("cutting:") or id.begins_with("cat:")):
				continue
			if await _use(id):
				check(id in e.found, "%s is found" % id)
			flowers += int(id.begins_with("flower:"))
			cuttings += int(id.begins_with("cutting:"))
			cats += int(id.begins_with("cat:"))
	check(flowers == 11 and cuttings == 8 and cats == 7, "%d flowers, %d cuttings, %d cats lie about" % [flowers, cuttings, cats])
	check(e.found_of("cutting") == City.total("cutting") and e.found_of("cat") == City.total("cat"), "all cuttings and cats: %d, %d" % [e.found_of("cutting"), e.found_of("cat")])
	for id in City.FLOWERS["street"].keys() + City.FLOWERS["harbor"].keys():
		check(Text.PRESSED.has(id), "flower %s has words" % id)
	for id in City.CUTTINGS["street"].keys() + City.CUTTINGS["harbor"].keys():
		check(Text.CUTTINGS.has(id), "cutting %s has words" % id)
	# once found, gone; and all twelve make the flower seller tell her something
	e.add_found("flower:daisy")
	await _go("street", "market")
	check(world.area.extra.filter(func(q): return str(q.id).begins_with("flower:")).is_empty(), "what she has picked up lies there no more")
	await _use("npc:flowers")
	_hear("q_flowers_all")
	check(e.has_flag("flowers_told"), "the flower seller has told her")
	# the other road: the cats run
	await _start("roam_fed")
	e = world.engine
	await _use("cat:3")
	check("cat:3" in e.found and world.act2.city._cats[3].run > 0.0, "the other road: the cat runs away")
	await _some(2.0)
	check(not world.act2.city._cats[3].node.visible, "... and is gone")

# ---------------------------------------------------------------- after the story

func _test_roam() -> void:
	for c in ["roam", "roam_fed"]:
		await _start(c)
		var e = world.engine
		check(world.act2.time_runs() and not world._night_is_held(), "%s: the clock runs" % c)
		var h: float = world.clock.hour
		await _some(3.0)
		check(world.clock.hour != h, "%s: it does (%.3f, %.3f)" % [c, h, world.clock.hour])
		# the cab, there and back
		world.player.put(world.area.spots["cabman"][0] + Vector3(-1.4, 0, 0.6), 0.0)
		await _some(0.4)
		await _use("npc:cabman")
		check(world.dlg.scene_id == "cab", "%s: the cabman asks where to" % c)
		world.hud.dialogue_skip()
		_press(1)
		var n := 0
		while world.mode == "dialogue" and n < 20:
			n += 1
			_press(1)
		await _wait(func(): return world.area.id == "harbor" and world.mode == "play", 12.0)
		check(world.area.id == "harbor", "%s: the cab goes to the harbor" % c)
		await _use("cigar_door")
		check(world.area.id == "harbor", "%s: the cigar shop is shut" % c)
		await _use("npc:cabman")
		n = 0
		while world.mode == "dialogue" and n < 20:
			n += 1
			_press(1)
		await _wait(func(): return world.area.id == "street" and world.mode == "play", 12.0)
		check(world.area.id == "street", "%s: and back" % c)
		# home, the bed, the table
		await _go("house", "bedside")
		await _use("bed")
		check(world.dlg.scene_id == "bed", "%s: the bed asks how long" % c)
		_press(2)
		await _wait(func(): return world.mode == "play" and world.act2.world == world and e.has_flag("slept_once"), 12.0)
		check(e.has_flag("slept_once") and world.area.id == "house", "%s: she has slept (%.1f)" % [c, world.clock.hour])
		await _use("front_door")
		if e.path == "fight" and e.dose_due() and not world.act2.city.dark():      # the dose ran out while she slept: she says so once, by day
			await _some(1.0)
			check(world.area.id == "house" and e.has_flag("due_told:%d" % e.dose_day), "%s: the dose has run out: she says so before she goes" % c)
			await _use("front_door")
		await _wait(func(): return world.area.id == "street" and world.mode == "play", 12.0)
		check(world.area.id == "street", "%s: her door leads out" % c)
		if c == "roam":
			e.day = e.dose_day + 2
			world.clock.day = e.day
			await _go("house", "from_street")
			check(e.dose_due(), "the dose has run down")
			await _use("table")
			check(not e.dose_due() and e.tolerance_bonus > 0.0, "a new dose at the table")

# ---------------------------------------------------------------- phase 3

func _finish_ending() -> void:
	check(world.mode == "ending", "the end of phase 3 (%s)" % world.mode)
	for i in 240:
		_step()
	world.press_a()
	_step()
	await _wait(func(): return world.mode == "play", 8.0)
	check(world.mode == "play" and world.engine.has_flag("part3_over"), "after it she is free")

func _test_fight() -> void:
	await _start("name")
	var e = world.engine
	for f in ["letters_il", "letters_it", "lilith", "part2_over"]:
		e.set_flag(f)
	e.set_mission("")
	await _go("house", "from_street")
	check(await _wait(func(): return e.has_flag("part3") and world.mode == "play", 20.0), "part 3 begins by itself (%s)" % world.mode)
	check(e.mission == "knock3" and absf(world.clock.hour - 19.5) < 0.1, "Monday evening, half past seven: a knock (%s, %.2f)" % [e.mission, world.clock.hour])
	await _some(3.5)
	await _use("front_door")
	_hear("p3_silver")
	check(e.mission == "dose3" and e.has_item("watch_new"), "the man with the watch: on to the table (%s)" % e.mission)
	check(world.speaker("silver") == null and world.area.things["front_shut"].visible, "he is gone and the door is shut")
	await _use("table")
	_hear("p3_dose")
	check(e.dose_day > 0 and e.sun_dps() == 0.0, "the first dose holds the sun off (%.1f)" % e.sun_dps())
	check(e.mission == "ask_flower" and e.with_her == "witness", "he comes along to the market (%s, '%s')" % [e.mission, e.with_her])
	await _use("front_door")
	await _wait(func(): return world.area.id == "street" and world.mode == "play", 12.0)
	check(world._follower != null, "he walks with her")
	check(not world.goal_points().is_empty(), "the compass shows the flower seller")
	await _go("street", "market")
	await _use("npc:flowers")
	_hear("p3_flower")
	check(e.mission == "first_light", "wait by the steps (%s)" % e.mission)
	check(not world.goal_points().is_empty(), "the compass shows the steps")
	await _use("canal_steps")
	_hear("p3_wait")
	check(await _wait(func(): return world.mode == "dialogue" and world.dlg.scene_id == "p3_dawn", 16.0), "first light (%s, %.1f)" % [world.mode, world.clock.hour])
	_hear("p3_dawn")
	check("lucia" in e.ingredients and e.mission == "home_sun", "Santa Lucia: hers (%s)" % e.mission)
	check(world.act2.time_runs(), "now the clock runs")
	var h: float = world.clock.hour
	await _some(2.0)
	check(world.clock.hour > h, "... it does")
	await _use("house_door")
	await _wait(func(): return world.area.id == "house" and world.mode == "play" and e.mission == "clock_nine", 14.0)
	check(e.mission == "clock_nine" and absf(world.clock.hour - 20.6) < 0.2, "Tuesday evening (%s, %.2f)" % [e.mission, world.clock.hour])
	await _go("street", "market")
	check(world.speaker("silver") != null, "he stands under the clock")
	world.player.put(world.area.spots["under_clock"][0] + Vector3(4.0, 0, 1.5), 0.0)
	check(await _wait(func(): return world.mode == "dialogue", 4.0), "he speaks to her")
	_hear("p3_clock")
	await _finish_ending()
	check(world.speaker("silver") == null and e.with_her == "", "the man is gone, and she is alone")
	check(e.mission == "", "nothing left to do")

func _test_embrace() -> void:
	await _start("lesson")
	var e = world.engine
	for f in ["lesson", "first_lives", "lesson_home", "part2_over", "tbc2_said"]:      # (a save of v4 test 2: the line has been said)
		e.set_flag(f)
	e.set_mission("")
	await _go("house", "from_street")
	check(await _wait(func(): return e.has_flag("part3") and world.mode == "play", 20.0), "part 3 begins by itself in an old save (%s)" % world.mode)
	check(e.mission == "knock3", "a knock (%s)" % e.mission)
	await _some(3.0)
	await _use("front_door")
	_hear("p3_parasol")
	check(e.mission == "blood3" and world.speaker("parasol") == null, "look for the blood (%s)" % e.mission)
	await _use("front_door")
	await _wait(func(): return world.area.id == "street" and world.mode == "play", 12.0)
	check(not world.goal_points().is_empty(), "the compass shows where")
	await _go("street", "market")
	for i in 3:
		var at: Vector3 = world.act2.TRAIL[i]
		at.y = world.area.ground(at)
		world.player.put(at + Vector3(-1.0, 0, 0.4), 0.0)
		await _some(3.0)
		check(e.has_flag("blood3_%d" % i), "blood %d is seen" % i)
	check(e.mission == "water3", "to the water (%s)" % e.mission)
	world.player.put(world.area.spots["by_rail"][0] + Vector3(0.4, 0, -3.0), 0.0)
	check(await _wait(func(): return world.mode == "dialogue", 6.0), "she finds him")
	_hear("p3_hurt")
	check(e.mission == "clock3" and (e.has_flag("saved_fourth") or e.has_flag("ended_fourth")), "on to the clock (%s)" % e.mission)
	check(world._pose == "stand", "she stands (%s)" % world._pose)
	world.player.put(world.area.spots["under_clock"][0] + Vector3(4.0, 0, 1.5), 0.0)
	check(await _wait(func(): return world.mode == "dialogue", 6.0), "the thin man speaks")
	_hear("p3_accept")
	await _finish_ending()
	check(world.speaker("silver") == null and world.speaker("thin") == null, "they are gone")

## In the middle of each scene of phase 3 and of the errands: the same line and the same people after Resume.
func _test_resume3() -> void:
	for q in [["monday", "house", "parlour", "p3_silver", 6, 99], ["monday", "house", "parlour", "p3_silver", 10, 99], ["monday", "house", "from_street", "p3_dose", 3, 99], ["dawn", "street", "by_chain", "p3_dawn", 4, 99],
			["tuesday", "street", "market", "p3_clock", 5, 99], ["fourth", "house", "bedside", "p3_parasol", 5, 99], ["trail", "street", "market", "p3_hurt", 3, 99], ["trail", "street", "market", "p3_hurt", 8, 0],
			["trail", "street", "market", "p3_hurt", 9, 1], ["accept", "street", "market", "p3_accept", 6, 99], ["accept", "street", "market", "p3_accept", 13, 0], ["roam", "street", "market", "q_organ_back", 2, 0]]:
		await _start(q[0])
		var e = world.engine
		if world.mode == "dialogue":
			_hear(world.dlg.scene_id)
		await _go(q[1], q[2])
		await _some(1.0)
		if world.mode == "play":
			world.start_dialogue(q[3])
		var n := 0
		while n < int(q[4]) and world.mode == "dialogue":
			n += 1
			if str(world.dlg.view().get("kind", "")) == "choice" and int(q[5]) < 9:
				world.hud.dialogue_skip()
				world._on_dialogue_option(int(q[5]))
				_step()
			else:
				_press(1)
		var line: String = world.dlg.node_id
		check(world.mode == "dialogue" and world.dlg.scene_id == q[3], "%s: still talking after %d lines (%s %s)" % [q[3], n, world.mode, world.dlg.scene_id])
		world.save_game()
		var npcs := _npc_ids()
		check(world.resume(), "%s: resumes at line %s" % [q[3], line])
		check(world.mode == "dialogue" and world.dlg.scene_id == q[3] and world.dlg.node_id == line, "%s: the same line after Resume (%s, %s)" % [q[3], line, world.dlg.node_id])
		var again := _npc_ids()
		for id in npcs:
			if id != "":
				check(id in again, "%s, line %s: %s is there again after Resume (%s)" % [q[3], line, id, str(again)])
		for id in again:
			if id != "":
				check(id in npcs, "%s, line %s: nobody new after Resume: %s" % [q[3], line, id])
		_hear(q[3])

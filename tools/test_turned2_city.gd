extends "res://tools/test_turned2.gd"

## Headless test for Turned (3D), the city and phase 3 (turned2_city.gd, turned2_act4.gd): the market's gate and people, the five errands,
## every find, the notebook's page, the cab, the bed, and phase 3 on both roads with a Resume in the middle of every scene.
##   -- errands | errands2 | finds | finds2 | map | resume4 | roam | fight | embrace | resume3: only these parts (they can run at the same time); none = all
##   APPDATA=<empty folder> godot --headless --path . --audio-driver Dummy --script res://tools/test_turned2_city.gd

const Folk = preload("res://scripts/games/turned2/turned2_folk.gd")
const City = preload("res://scripts/games/turned2/turned2_city.gd")
const Finds = preload("res://scripts/games/turned2/turned2_finds.gd")
const MapView = preload("res://scripts/games/turned2/turned2_map.gd")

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
	for q in [["errands", _test_errands], ["errands2", _test_errands2], ["finds", _test_finds], ["finds2", _test_finds2], ["map", _test_map], ["resume4", _test_resume4], ["roam", _test_roam], ["fight", _test_fight], ["embrace", _test_embrace], ["resume3", _test_resume3]]:
		if _part(q[0]):
			await q[1].call()
			print("  %s done at %d s" % [q[0], Time.get_ticks_msec() / 1000])
	world.discard = true
	game.queue_free()
	await process_frame
	Save.clear()

func _some(seconds: float) -> void:
	await _wait(func(): return false, seconds)

## Everybody has hours now (turned2_folk.gd): the clock goes on until somebody is at the place where the errands know them, and she
## goes there. False: nobody sees them.
func _find(id: String) -> bool:
	var f = world.act2.city.folk
	if not f.on() or not world.area.id in Folk.OUTDOOR or not Folk.Data.PEOPLE.has(id) or f._pinned.has(id):
		var w0 = world.speaker(id)
		return w0 != null and w0.visible
	var now = world.speaker(id)                                    # (the cabman of the night has the same name)
	if now != null and now.visible and f.at_post(now.get_meta("pid", id)):
		return true
	var was: float = world.clock.day * 24.0 + world.clock.hour
	for i in 24 * 6:
		var t := was + i * 0.5
		world.clock.day = int(t / 24.0)
		world.clock.hour = fmod(t, 24.0)
		if f.at_post(id) and (i == 0 or f.state(id).left > 0.6):
			break
	var e = world.engine                                           # days may have gone by: she has taken her dose, as the front door tells her to
	e.day = maxi(e.day, int(world.clock.day))
	if e.dose_due():
		e.take_dose()
	var at: Array = f.find(id)
	if at[0] != world.area.id:
		return false
	for k in 40:                                                   # near enough to be seen, not on their feet
		var q: Vector3 = at[1] + Vector3(sin(k * 0.7), 0, cos(k * 0.7)) * (1.7 + 0.1 * k)
		q.y = world.area.ground(q)
		if world.area.is_free(q, 0.3):
			world.player.put(q, 0.0)
			break
	f.arrive()
	await _some(0.3)
	var w = world.speaker(id)
	return w != null and w.visible

## She stands before somebody or something, looks at it, and presses A: what is offered must be this.
func _use(id: String, at := Vector3.INF) -> bool:
	var p := at
	var look := at
	if id.begins_with("npc:"):
		await _find(id.substr(4))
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
	for id in ["grinder", "flowers", "cabman", "boy", "dealer", "mk_baker", "mk_books", "paper_boy", "reader"]:
		check(await _find(id), "%s is on the market (%s)" % [id, str(_npc_ids())])
	world.clock.hour = 17.0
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
	check(await _find("boy"), "duke: the boy is by the pump")
	world.act2.city._duke.node.position = at + Vector3(-3, 0, 1)
	await _use("npc:boy")
	_hear("q_duke_home")
	check(e.quest("duke") == "done" and "flower:daisy" in e.found, "duke: home, and a daisy for her")
	# flour, both ways
	for way in [0, 1]:
		await _market(17.0)
		e = world.engine
		await _use("npc:dealer")
		_hear("q_flour")
		check(e.quest("flour") == "go" and (world.speaker("thief") == null or not world.speaker("thief").visible), "flour: nobody at the sacks by day")
		world.clock.hour = 21.0
		await _some(10.0)
		await _go("street", "market")
		check(await _find("thief") and world.act2.city.dark(), "flour: somebody at the sacks after dark")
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
			check(await _find("dealer"), "flour: the dealer waits for her")
			await _use("npc:dealer")
			_hear("q_flour_dealer")
			check(e.quest("flour") == "done", "flour: done (%s)" % e.quest("flour"))
	# the lamps
	await _market(21.5)
	e = world.engine
	check(await _find("lamplighter") and world.speaker("lamplighter").position.x < -10.0, "lamps: he is on the market after dark")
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
	check(await _find("bench_man"), "lamps: a man sleeps under the third")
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
	check(j._at == "city" and j._tabs.story.visible, "the notebook opens on the city's page")
	j.show_page("story")
	check(j._at == "story", "and turns back to the story")
	world.hud.close_menu()

# ---------------------------------------------------------------- the errands 6 to 11 (turned2_errands.gd)

## A close look at a moth or a soldier: it ends by itself, or with A.
func _end_still(what: String) -> void:
	check(world.mode == "still", "%s: the view goes up to it (%s)" % [what, world.mode])
	await _some(0.9)
	world.press_a()
	_step()
	check(world.mode == "play", "%s: and back again (%s)" % [what, world.mode])
	world.act2.city._lines = []
	world.hud.clear_caption()

func _talk_ways(scene: String, ways: Dictionary) -> void:
	check(world.mode == "dialogue" and world.dlg.scene_id == scene, "%s is being said (%s)" % [scene, world.mode])
	var n := 0
	while world.mode == "dialogue" and n < 80:
		n += 1
		if str(world.dlg.view().get("kind", "")) == "choice":
			world.hud.dialogue_skip()
			world._on_dialogue_option(int(ways.get(world.dlg.node_id, 0)))
			_step()
		else:
			_press(1)

func _test_errands2() -> void:
	# the regiment
	await _market(11.0)
	var e = world.engine
	var city = world.act2.city
	var er = city.errands
	for id in ["toymaker", "photographer", "mourner", "manager", "watchman"]:
		check(await _find(id), "%s has a place in the street (%s)" % [id, str(_npc_ids())])
	world.clock.hour = 11.0
	await _use("npc:toymaker")
	_hear("q_soldiers")
	check(e.quest("soldiers") == "go" and city.points().size() == 1, "soldiers: she looks for them (%s, %s)" % [e.quest("soldiers"), str(city.points())])
	for k in Finds.SOLDIERS:
		if Finds.SOLDIERS[k][0] != world.area.id:
			await _go(Finds.SOLDIERS[k][0], "from_city")
		if await _use("soldier:" + str(k)):
			await _end_still(str(k))
	check(e.found_of("soldier") == 9 and e.quest("soldiers") == "then", "soldiers: all nine (%d, %s)" % [e.found_of("soldier"), e.quest("soldiers")])
	await _go("street", "market")
	await _use("npc:toymaker")
	_hear("q_soldiers_back")
	check(e.quest("soldiers") == "done" and (e.has_flag("kept_drummer") or e.has_flag("kept_bent")) and er._row.filter(func(n): return n.visible).size() == 9, "soldiers: home, and one is hers (%d on the table)" % er._row.filter(func(n): return n.visible).size())
	# the plates
	await _use("npc:photographer")
	_hear("q_plates")
	check(e.quest("plates") == "go" and not er._tripod.visible, "plates: she has his camera")
	for k in Finds.PLATES:
		await _use("plate_" + str(k))
		check(world.mode == "plate" and er.plate.on and not er.plate.ready_, "plate %s: under the cloth (%s)" % [k, world.mode])
		await _some(2.0)
		check(world.hud.a_label == "away", "plate %s: she may leave it (%s)" % [k, world.hud.a_label])
		world.press_a()
		check(world.mode == "play" and not e.has_flag("plate_" + str(k)), "plate %s: left" % k)
		_step()
		await _use("plate_" + str(k))
		er.plate.turn(er.plate.away())
		_step()
		check(er.plate.ready_, "plate %s: it stands on the cross (%s)" % [k, str(er.plate.away())])
		world.press_a()
		await _some(3.0)
		check(er.plate.left > 0.0, "plate %s: the shutter is open" % k)
		er.plate.turn(Vector2(0.05, 0.0))
		_step()
		check(er.plate.left < 0.0 and not e.has_flag("plate_" + str(k)), "plate %s: she moved, so it is not taken" % k)
		await _some(0.5)
		er.plate.turn(er.plate.away())
		_step()
		world.press_a()
		await _some(9.2)
		check(e.has_flag("plate_" + str(k)) and world.mode == "play", "plate %s: taken (%s)" % [k, world.mode])
	check(e.quest("plates") == "then", "plates: all three (%s)" % e.quest("plates"))
	await _go("street", "market")
	await _use("npc:photographer")
	_hear("q_plates_back")
	check(e.quest("plates") == "done" and e.has_flag("portrait") and er._tripod.visible, "plates: done, and he has taken hers")
	# the widow's stone
	world.player.put(world.area.spots["mourner"][0] + Vector3(-1.4, 0, 1.0), 0.0)
	await _some(1.0)
	await _use("stone_ship")
	check(e.quest("stone") == "" and world.mode == "play", "stone: without her there is nothing to look for")
	await _some(0.5)
	await _use("npc:mourner")
	_hear("q_stone")
	check(e.quest("stone") == "go", "stone: she looks for it")
	await _use("stone_lamb")
	check(world.mode == "play" and world.hud.caption_busy(), "stone: the lamb is not asked about")
	world.hud.clear_caption()
	for k in ["anchor", "ship", "column"]:
		await _use("stone_" + k)
		_talk_ways("q_stone_" + k, {"c1": 0})
		check(e.quest("stone") == "go" and world.speaker("mourner").position.distance_to(Vector3(Finds.STONES[k], 0, -17.0)) < 1.6, "stone: %s: she comes, and it is not his" % k)
	await _use("stone_hands")
	_talk_ways("q_stone_hands", {"c1": 0})
	check(e.quest("stone") == "done" and world.mode == "play", "stone: found (%s)" % e.quest("stone"))
	# the prompter, right and wrong
	for way in [0, 1]:
		await _market(21.0)
		e = world.engine
		city = world.act2.city
		er = city.errands
		world.player.put(world.area.spots["manager"][0] + Vector3(1.6, 0, 0.8), 0.0)
		await _some(1.0)
		await _use("npc:manager")
		var all := _npc_ids().size()
		_press(4)
		check(world.dlg.node_id == "c1", "prompter: he asks whether she is ready (%s)" % world.dlg.node_id)
		world.hud.dialogue_skip()
		world._on_dialogue_option(0)
		_step()
		check(er.on_stage and world.speaker("harrow") != null and world.speaker("lady") != null and world.speaker("locksmith") != null, "prompter: the curtain is up")
		_talk_ways("q_prompter", {"c2": way, "c3": way, "c4": way})
		check(e.quest_done("prompter") and "page:last" in e.found, "prompter, way %d: %s, and the last page" % [way, e.quest("prompter")])
		check(not er.on_stage and _npc_ids().size() == all and world.speaker("harrow") == null, "prompter: the curtain is down")
	# the crate
	for way in [0, 1]:
		await _market(21.5)
		e = world.engine
		city = world.act2.city
		er = city.errands
		e.set_flag("part3_over")
		await _go("harbor", "from_cab")
		await _some(0.6)
		check(await _find("crate_man") or await _find("docker"), "crate: he is on the quay after dark")
		await _use("npc:docker")
		_hear("q_crate")
		check(e.quest("crate") == "go", "crate: she listens")
		await _use("crate_oranges")
		await _some(0.4)
		var quiet: float = er.heard
		await _use("crate_wool")
		await _some(0.4)
		check(er.heard > quiet and quiet > 0.0, "crate: louder where it is nearer (%.2f, %.2f)" % [quiet, er.heard])
		await _use("crate_ticks")
		_talk_ways("q_crate_ticks", {"c1": way})
		await _some(0.4)
		check(e.quest("crate") == "done" and not world.area.things["crate_ticks"].visible and er._bird == null, "crate, way %d: done, and it is gone" % way)
	# the moths
	await _market(22.0)
	e = world.engine
	world.player.put(world.area.spots["watchman"][0] + Vector3(0.4, 0, -1.8), 0.0)
	await _some(1.0)
	await _use("npc:watchman")
	_hear("q_moths")
	for k in Finds.MOTHS:
		if Finds.MOTHS[k][0] != world.area.id:
			await _go(Finds.MOTHS[k][0], "from_city")
		if await _use("moth:" + str(k)):
			await _end_still(str(k))
			check(world.act2.city.errands._moths["moth:" + str(k)].fly > 0.0, "%s flies up" % k)
		if world.area.id == "harbor":
			await _go("street", "market")
	check(e.quest("moths") == "then", "moths: all eight (%d, %s)" % [e.found_of("moth"), e.quest("moths")])
	world.player.put(world.area.spots["watchman"][0] + Vector3(0.4, 0, -1.8), 0.0)
	await _some(1.0)
	await _use("npc:watchman")
	_hear("q_moths_back")
	check(e.quest("moths") == "done", "moths: done")

# ---------------------------------------------------------------- the finds

## The pages, and that by day no moth is there; every find has words, a place, and a quarter on the map.
func _test_finds2() -> void:
	check(Text.PAGES.size() == 10 and Text.MOTHS.size() == 8 and Text.SOLDIERS.size() == 9 and City.all_finds() == 57, "ten pages, eight moths, nine soldiers: %d finds" % City.all_finds())
	for q in [[Finds.PAGES, Text.PAGES, 9], [Finds.MOTHS, Text.MOTHS, 8], [Finds.SOLDIERS, Text.SOLDIERS, 9]]:
		check(q[0].size() == q[2], "%d places for them" % q[0].size())
		for k in q[0]:
			check(q[1].has(k), "%s has words" % k)
	await _market(11.0)
	var e = world.engine
	check(world.act2.city.hidden("moth:hawk") == 1, "no moth by day")
	for place in [["street", "market"], ["harbor", "from_city"]]:
		await _go(place[0], place[1])
		for k in Finds.PAGES:
			if Finds.PAGES[k][0] == place[0]:
				await _use("page:" + str(k))
				check(("page:" + str(k)) in e.found, "page %s is found" % k)
				world.act2.city._lines = []
				world.hud.clear_caption()
	check(e.found_of("page") == 9, "nine pages lie about, the tenth is the stage manager's (%d)" % e.found_of("page"))
	# all of it hangs in her bedroom
	for id in City.lie():
		e.add_found(id)
	for f in ["plate_tower", "plate_barge", "plate_church", "portrait", "kept_bent"]:
		e.set_flag(f)
	e.set_quest("plates", "done")
	e.set_quest("soldiers", "done")
	var bare := 0
	await _go("house", "bedside")
	await _some(0.5)
	bare = world.extras._here.get_child_count()
	check(bare >= 45 and e.has_flag("shelf_seen"), "her bedroom has filled up: %d things" % bare)
	# asked only after she had them all: he gets them at once
	await _start("roam")
	world.clock.hour = 11.0
	for k in Finds.SOLDIERS:
		world.engine.add_found("soldier:" + str(k))
	await _go("street", "market")
	await _use("npc:toymaker")
	_hear("q_soldiers")
	check(world.engine.quest("soldiers") == "then", "soldiers: found before he asked (%s)" % world.engine.quest("soldiers"))

# ---------------------------------------------------------------- the map

func _test_map() -> void:
	var py := FileAccess.get_file_as_string("res://tools/turned2_map.py")
	var num := func(p: String) -> Array:
		var r := RegEx.create_from_string(p).search(py)
		return [] if r == null else Array(r.strings).slice(1).map(func(s): return float(s))
	check(num.call("SIZE\\s*=\\s*\\((\\d+), ?(\\d+)\\)") == [MapView.SHEET.x, MapView.SHEET.y], "the sheet is as big as the picture's")
	for f in MapView.FRAMES:
		var q: Array = num.call("[\"']%s[\"']: ?\\(\\((-?[\\d.]+), ?(-?[\\d.]+), ?-?[\\d.]+, ?-?[\\d.]+\\), ?\\((\\d+), ?(\\d+)\\), ?([\\d.]+)\\)" % (f if f in ["harbor", "sewer"] else "street"))
		check(q == [MapView.FRAMES[f][0].x, MapView.FRAMES[f][0].y, MapView.FRAMES[f][1].x, MapView.FRAMES[f][1].y, MapView.FRAMES[f][2]], "%s lies where the picture has it (%s)" % [f, str(q)])
	check(ResourceLoader.exists(MapView.PIC), "the picture is there")
	await _market(11.0)
	var city = world.act2.city
	var sum := Vector2i.ZERO
	for q in MapView.QUARTERS:
		var n: Vector2i = city.found_in(q)
		check((n.y > 0 or q in ["hill", "rail", "sewer"]) and Text.MAP.has(q), "%s: %d things to find, and a name" % [q, n.y])
		sum += n
	check(sum.y == City.all_finds(), "the quarters have all %d finds between them (%d)" % [City.all_finds(), sum.y])
	for h in MapView.HOUSES:
		check(Text.MAP.has(h), "%s has a name on the map" % h)
	for k in Finds.WHERE:
		var at: Array = Finds.WHERE[k]
		if at[0] == "street" and (world.area.spots.has(k) or not world.area.interact(k).is_empty()):
			var there: Vector3 = world.area.spots[k][0] if world.area.spots.has(k) else world.area.interact(k).pos
			check(Vector2(there.x - at[1].x, there.z - at[1].z).length() < 0.6, "%s stands where the map has it (%s, %s)" % [k, str(there), str(at[1])])
	# what the story asks for has a place on the map in every room
	for m in Text.MISSIONS:
		if not m in ["", "priest_in", "road", "dawn_gate"] and MapView.GOAL_AT.has(m):
			var g = MapView.GOAL_AT[m]
			check(g is Array or MapView.HOUSES.has(g), "goal %s: a house or a point (%s)" % [m, str(g)])
	var j = world.hud._journal
	world.engine.set_quest("letters", "go")
	for id in [["street", "market"], ["harbor", "from_city"], ["house", "bedside"], ["bakery", ""], ["church", ""]]:
		if id[1] == "":
			world.engine.set_flag("been_" + id[0])
			continue
		await _go(id[0], id[1])
		world.hud.set_revealed("menu", true)
		world.hud.toggle_map()
		check(j.on_map(), "%s: M opens the map" % id[0])
		check(j._map.her()[0] in MapView.FRAMES, "%s: she stands on it (%s)" % [id[0], str(j._map.her())])
		j._map.toggle()
		check(j._map._to > 1.5, "%s: it comes nearer" % id[0])
		j._map.toggle()
		check(j._map._to == 1.0, "%s: and goes back" % id[0])
		world.hud.toggle_map()
		check(not j.visible, "%s: M shuts it" % id[0])
	check(city.on_map().size() >= 3, "marks on the map (%d)" % city.on_map().size())

# ---------------------------------------------------------------- a Resume in the middle of the new scenes

## Whoever is there for the scene's sake: those who speak in it, and those who are nobody of the city's people.
func _cast_ids(scene: String) -> Array:
	var say := {}
	for n in world.dlg.scenes.get(scene, {}).get("nodes", {}).values():
		if n is Dictionary:
			say[str(n.get("speaker", ""))] = true
	return world._npcs.filter(func(m): return is_instance_valid(m) and not m.is_queued_for_deletion() and (say.has(m.id) and m.visible or not m.has_meta("pid"))).map(func(m): return m.id)

func _test_resume4() -> void:
	for q in [["q_soldiers_back", "street", "market", 11.0, 3, 0], ["q_plates_back", "street", "market", 11.0, 3, 0], ["q_stone_hands", "street", "from_church", 11.0, 3, 0], ["q_prompter", "street", "market", 21.5, 7, 0],
			["q_prompter", "street", "market", 21.5, 13, 1], ["q_crate_ticks", "harbor", "from_cab", 21.5, 3, 0], ["q_crate_ticks", "harbor", "from_cab", 21.5, 4, 1], ["q_moths_back", "street", "market", 22.0, 3, 0]]:
		await _start("roam")
		world.engine.set_flag("part3_over")
		world.clock.hour = q[3]
		var quest: String = {"q_soldiers_back": "soldiers", "q_plates_back": "plates", "q_stone_hands": "stone", "q_crate_ticks": "crate", "q_moths_back": "moths"}.get(q[0], "")
		if quest != "":
			world.engine.set_quest(quest, "then" if q[0].ends_with("_back") else "go")
		await _go(q[1], q[2])
		await _some(0.6)
		check(world.start_dialogue(q[0]), "%s begins" % q[0])
		var n := 0
		while n < int(q[4]) and world.mode == "dialogue":
			n += 1
			if str(world.dlg.view().get("kind", "")) == "choice":
				world.hud.dialogue_skip()
				world._on_dialogue_option(0 if world.dlg.node_id == "c1" and q[0] == "q_prompter" else int(q[5]))      # (c1: is she ready?)
				_step()
			else:
				_press(1)
		var line: String = world.dlg.node_id
		check(world.mode == "dialogue" and world.dlg.scene_id == q[0], "%s: still talking after %d lines" % [q[0], n])
		world.save_game()
		var npcs := _cast_ids(q[0])
		var stage: bool = world.act2.city.errands.on_stage
		check(world.resume(), "%s: resumes at line %s" % [q[0], line])
		check(world.mode == "dialogue" and world.dlg.scene_id == q[0] and world.dlg.node_id == line, "%s: the same line after Resume (%s, %s)" % [q[0], line, world.dlg.node_id])
		check(world.act2.city.errands.on_stage == stage, "%s, line %s: the stage is as it was (%s)" % [q[0], line, str(stage)])
		var again := _cast_ids(q[0])
		for id in npcs:
			check(id == "" or id in again, "%s, line %s: %s is there again after Resume (%s)" % [q[0], line, id, str(again)])
		for id in again:
			check(id == "" or id in npcs, "%s, line %s: nobody new after Resume: %s" % [q[0], line, id])
		_talk_ways(q[0], {})
		check(world.mode == "play" and not world.act2.city.errands.on_stage, "%s: and it ends as it should (%s)" % [q[0], world.mode])

# ---------------------------------------------------------------- the first finds

func _test_finds() -> void:
	check(Text.PRESSED.size() == 12 and Text.CUTTINGS.size() == 8, "twelve flowers and eight cuttings have their words")
	var flowers := 0
	var cuttings := 0
	var cats := 0
	await _start("roam")
	var e = world.engine
	for place in [["street", "market"], ["harbor", "from_city"], ["works", "square"]]:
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
	check(flowers == 11 and cuttings == 8 and cats == 10, "%d flowers, %d cuttings, %d cats lie about" % [flowers, cuttings, cats])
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

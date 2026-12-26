extends SceneTree

## Screenshots of The Runner 2 (needs a window, not --headless):
##   godot --path . --resolution 1280x720 --script res://tools/shot_runner2.gd -- <out_dir>
## The Landing, creation, the port on foot, the Port desk, Market, Shipyard (two tabs), the ship's decks,
## a fight on the cargo deck, space, the pause card. It writes the game's autosave and puts the
## owner's real one back afterwards.

const SAVE := "user://runner2_save.json"

var out_dir := ""
var game: Control

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://runner2_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	var backup := FileAccess.get_file_as_string(SAVE) if FileAccess.file_exists(SAVE) else ""
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await _wait(3)
	change_scene_to_file("res://scenes/games/runner2/runner2.tscn")
	await _wait(40)
	game = current_scene
	game.set_meta("no_focus_pause", true)   # the owner may be using the PC: losing focus must not pause the run
	# Never send a test run to the owner's account ("new save wins" would put it over the real run).
	if game.cloud != null:
		game.cloud.queue_free()
		game.cloud = null
	await _shot("01_landing")
	game.home.start_mode(game.home.cfg["modes"][0])
	await _wait(10)
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	var c = game.creator
	c.cap.name = "Mira Vale"
	c.cap.gender = "Female"
	c._go("race")
	await _shot("02_create_race")
	c._go("perks")
	c._toggle("G07")
	c._toggle("G12")
	c._go("summary")
	c._finish()
	await _wait(8)
	if OS.get_cmdline_user_args().has("film"):
		# plan step 8 (pass "film" after the folder): one picture from the middle of each shot of the
		# opening film, then the one prologue card left after it
		var fl = game.film
		print("FILM secs ", fl.total_secs(), " captain ", fl.captain, " model ", fl.hero_model)
		for i in fl.SHOTS.size():
			fl.jump(i, 4.5 if i < fl.SHOTS.size() - 1 else 3.6)
			await _wait(12)
			await _shot("film_%d_%s" % [i + 1, fl.SHOTS[i]])
		# the hub's tile / preview picture: the title shot without the Skip button (tools/runner2_art.py cuts it)
		fl.get_node("Skip").visible = false
		fl.get_node("TopBar").visible = false
		fl.jump(fl.SHOTS.size() - 1, 4.4)
		fl.set_process(false)
		var moth: Node3D = fl._p.moth      # closer on the Moth, bigger title: it has to read at 320x180
		fl._cam.position = moth.position + Vector3(-3.4, 0.9, 5.2)
		fl._cam.look_at(moth.position + Vector3(1.9, 1.5, -2.0))
		fl._big.add_theme_font_size_override("font_size", 118)
		fl._big.anchor_top = 0.08
		fl._big.anchor_bottom = 0.08
		fl._sub.add_theme_font_size_override("font_size", 44)
		fl._sub.anchor_top = 0.31
		fl._sub.anchor_bottom = 0.31
		await _wait(12)
		await _shot("film_title_clean")
		fl.set_process(true)
		fl.finish()
		await _wait(30)
		print("AFTER film: cards ", game._story_queue.size(), " screen ", game.screen, " film ", game.film)
		await _shot("film_8_after")
		game._skip_story()
		await _wait(5)
		game.home.pause()
		await _wait(10)
		game.home._show_options()
		await _wait(10)
		await _shot("film_9_options")
		if backup != "":
			var ff := FileAccess.open(SAVE, FileAccess.WRITE)
			ff.store_string(backup)
			ff.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if game.film != null:
		game.film.finish()
		await _wait(6)
	game._skip_story()
	await _wait(40)
	var e = game.engine
	e.clean = 9000
	e.dirty = 1200
	game.refresh_hud()
	await _shot("03_port")
	if OS.get_cmdline_user_args().has("story"):
		# Prologue + Act I on foot (pass "story" after the folder): the crate, then berth Gamma 7
		print("QUESTS start ", e.active_quests())
		game._on_used("ship")
		await _wait(40)
		await _shot("story_1_moth")
		game._on_used("hold")
		await _wait(30)
		await _shot("story_2_crate_card")
		while game._story_queue.size() > 0:
			game._skip_story()
			await _wait(5)
		print("K01 ", e.quest_state("K01"), " flags ", e.flags.keys())
		e.quests["N01"] = {"state": "done", "progress": 0}
		e.accept_quest("N02")
		e.debt = 0
		game._after_missions(e.auto_complete())
		game._flush_story()
		await _wait(10)
		while game._story_queue.size() > 0:
			game._skip_story()
			await _wait(5)
		var offered := []
		for o in e.quest_offers():
			if str(o[0]).begins_with("K"):
				offered.append(o)
		print("after debt: ", e.active_quests(), " K offers ", offered)
		e.loc = "scrapyard_gamma"
		game.show_walk("port")
		await _wait(45)
		await _shot("story_3_gamma_port")
		game._on_used("story")
		await _wait(60)
		await _shot("story_4_gamma_fight")
		for f in game.walk._foes:
			if f.alive:
				game.walk._kill(f)
		await _wait(110)
		await _shot("story_5_gamma_won")
		print("N03 ", e.quest_state("N03"), " ship ", e.ship, " active ", e.active_quests())
		game._after_encounter()
		await _wait(20)
		await _shot("story_6_core_card")
		# ---- Act II: through the Veil, office nine on Sunken Orbital, a crew member who is not Terran
		game._story_i = game._story_queue.size()
		game._show_story_card()
		await _wait(6)
		e.quests["M05"] = {"state": "active", "progress": 0}
		e.sector = "veil_expanse"
		e.loc = "sunken_orbital"
		e.complete("M05", 0)
		game._after_missions(["M05"])
		print("ACT2 M05 ", e.quest_state("M05"), " active ", e.active_quests())
		game._flush_story()
		await _wait(10)
		await _shot("story_7_recording_card")
		game._story_i = game._story_queue.size()
		game._show_story_card()
		await _wait(6)
		game.show_walk("port")
		await _wait(40)
		await _shot("story_8_sunken_port")
		game._on_used("story")
		await _wait(60)
		await _shot("story_9_office_fight")
		if game.walk != null and is_instance_valid(game.walk):
			for f in game.walk._foes:
				if f.alive:
					game.walk._kill(f)
			await _wait(110)
		print("K04 ", e.quest_state("K04"), " flag ", e.flags.has("r2_office_clear"))
		game._after_encounter()
		await _wait(20)
		await _shot("story_10_office_card")
		e.crew.append({"id": "C04", "loyalty": 60})
		game._after_missions(e.auto_complete())
		print("K05 ", e.quest_state("K05"), " M07 pick ", game.S.QUESTS.M07.pick)
		# ---- Act III: Kessel at home, the hunters, the raider's brig
		game._story_i = game._story_queue.size()
		game._show_story_card()
		for q in ["K06", "K08", "K07"]:
			e.accept_quest(q)
		e.sector = "ember_drift"
		e.loc = "meridian_station"
		e.quests["K08"].progress = 2
		game._after_missions(e.auto_complete())
		print("ACT3 K06 ", e.quest_state("K06"), " K08 ", e.quest_state("K08"))
		game._flush_story()
		await _wait(10)
		await _shot("story_11_kessel_card")
		game._story_i = game._story_queue.size()
		game._show_story_card()
		e.loc = "the_cinder_fort"
		game.show_walk("port")
		await _wait(40)
		await _shot("story_12_cinder_port")
		game._on_used("story")
		await _wait(60)
		await _shot("story_13_brig_fight")
		if game.walk != null and is_instance_valid(game.walk):
			for f in game.walk._foes:
				if f.alive:
					game.walk._kill(f)
			await _wait(110)
		print("K07 ", e.quest_state("K07"), " flag ", e.flags.has("r2_brig_clear"))
		game._after_encounter()
		await _wait(20)
		await _shot("story_14_brig_card")
		# ---- Act IV: the Ledger Core on foot, the talk, an ending
		game._story_i = game._story_queue.size()
		game._show_story_card()
		e.accept_quest("K09")
		e.sector = "hollow_deep"
		e.loc = "the_ledger_core"
		game.show_walk("port")
		await _wait(40)
		await _shot("story_15_core_port")
		game._on_used("story")
		await _wait(60)
		await _shot("story_16_core_fight")
		if game.walk != null and is_instance_valid(game.walk):
			for f in game.walk._foes:
				if f.alive:
					game.walk._kill(f)
			await _wait(110)
		game._after_encounter()
		await _wait(20)
		await _shot("story_17_core_talk")
		var blocks := []
		for i in e.choice_count("K09"):
			blocks.append([game.S.ENDING_ORDER[i], e.choice_block("K09", i).is_empty()])
		print("K09 ", e.quest_state("K09"), " can ", e.can_complete("K09"), " endings open ", blocks, " sign ", game._story_spot())
		var before: int = e.clean
		print("QUIET ", e.complete("K09", game.S.ENDING_ORDER.find("quiet")), " +", e.clean - before, " ending ", e.ending, " story ", e.pending_story)
		if backup != "":
			var tf := FileAccess.open(SAVE, FileAccess.WRITE)
			tf.store_string(backup)
			tf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("races"):
		# a line-up of every race, close (pass "races" after the folder)
		var w0 = game.walk
		w0.set_process(false)
		var races := ["terran", "kestrai", "mycelari", "verdanti", "thalassi", "ssaryn", "ssaryn_ash", "noctari", "synthari", "sskarn"]
		var models := ["Casual_Male", "Casual2_Female", "Worker_Male", "Doctor_Female_Young", "Suit_Female", "Soldier_Male", "Soldier_Female", "Suit_Male", "Casual_Male", "Casual_Male"]
		for i in races.size():
			var pp: Array = w0.person(models[i], 1.75, races[i])
			(pp[0] as Node3D).position = w0._pos + Vector3((i - 4.5) * 1.25, 0, 3.0)
			w0._root.add_child(pp[0])
		w0._hero.visible = false
		w0._cam.position = w0._pos + Vector3(0, 1.9, 9.2)
		w0._cam.look_at(w0._pos + Vector3(0, 1.0, 3.0))
		w0._cam.fov = 50.0
		await _wait(30)
		await _shot("races")
		if backup != "":
			var rf := FileAccess.open(SAVE, FileAccess.WRITE)
			rf.store_string(backup)
			rf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("estate"):
		# plan step 7 (pass "estate" after the folder): berth, warehouse, home, furniture, rank looks
		var Est = load("res://scripts/games/runner2/runner2_estate.gd")
		e.clean = 60000
		game.show_walk("port")
		await _wait(30)
		var fuel0: int = e.fuel_price()
		game.open_service("berth")
		await _wait(10)
		await _shot("estate_1_buy")
		print("BERTH price ", Est.berth_price(e, e.loc), " fuel before ", fuel0)
		game.dock._buy_berth()
		await _wait(10)
		e._stow("food", 6)
		print("STORE put ", Est.put(e, e.loc, "food", 4), " take ", Est.take(e, e.loc, "food", 1), " stored ", Est.store(e, e.loc), " cap ", Est.store_cap(e, e.loc), " fuel now ", e.fuel_price(), " home ", Est.home(e))
		for id in Est.FURNITURE_ORDER:
			if id != "rover":
				game.dock._buy_furn(id)
		await _wait(10)
		await _shot("estate_2_berth_page")
		print("FURN ", Est.furniture(e), " cap ", Est.store_cap(e, e.loc), " clean ", e.clean)
		game.dock.open("")
		await _wait(40)
		print("PORT door ", game.walk.level.legend.has("H"), " place ", game.place)
		var hc := Vector2i(-1, -1)
		for y in game.walk.level.map.size():
			if String(game.walk.level.map[y]).find("H") >= 0:
				hc = Vector2i(String(game.walk.level.map[y]).find("H"), y)
		game.walk._pos = game.walk._cell_pos(hc.x, hc.y + 1) + Vector3(0, 0, 1.5)
		await _wait(30)
		await _shot("estate_3_port_door")
		game._on_used("home")
		await _wait(50)
		await _shot("estate_4_quarters")
		print("HOME place ", game.place, " rows ", game.walk.level.map)
		var d0: int = e.day
		game._on_used("bed")
		await _wait(15)
		await _shot("estate_5_slept")
		print("REST day ", d0, " -> ", e.day, " again ", Est.can_rest(e))
		game._close_over()
		game._on_used("trophy")
		await _wait(10)
		game._close_over()
		game._on_used("chart")
		await _wait(10)
		game._close_over()
		game._on_used("home_out")
		await _wait(30)
		e.rep["terran_concord"] = 600
		print("RANK ", Est.rank_name(e, "terran_concord"), " office here ", e.has_service("office"))
		game.open_service("office")
		await _wait(10)
		game.dock._toggle_look("r2_uniform", "terran_concord")
		game.dock._toggle_look("r2_paint", "terran_concord")
		await _wait(10)
		await _shot("estate_6_office")
		game.dock.open("")
		await _wait(20)
		game.show_walk("port")
		await _wait(40)
		await _shot("estate_7_uniform")
		print("LOOKS uniform ", Est.uniform_color(e), " paint ", Est.paint_look(e))
		game.launch()
		await _wait(60)
		await _shot("estate_8_paint")
		if backup != "":
			var pf3 := FileAccess.open(SAVE, FileAccess.WRITE)
			pf3.store_string(backup)
			pf3.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("events"):
		# convoys and blockades (pass "events" after the folder)
		game.launch()
		await _wait(40)
		e.launch()
		var mp = game.map
		while e.blockade().is_empty() and e.day < 200:
			e.day += 1
		var blk: Dictionary = e.blockade()
		print("BLOCKADE day ", e.day, " ", blk, " prices x", e.BLOCKADE_PRICES)
		await _wait(50)
		var bw: Vector2 = e.pos_of(blk.world)
		var ring: float = float(mp.D.WORLDS[blk.world].r) + mp.BLOCKADE_LINE
		e.ship_pos = bw + Vector2(ring + 30.0, 0)
		mp._heading = PI
		await _wait(40)
		await _shot("events_1_blockade_seen")
		mp.set_process(false)
		mp._blk_inside = false
		mp._fly(Vector2(-34.0, 0), 0.016)
		mp.set_process(true)
		await _wait(20)
		print("LINE encounter ", e.encounter.get("kind", ""), " toll ", e.encounter.get("toll", 0), " ships ", mp._blk_ships.size())
		await _shot("events_2_blockade_card")
		game._choose("back")
		await _wait(20)
		print("BACK dist-ring ", int(e.ship_pos.distance_to(bw) - ring), " enc ", e.encounter.is_empty())
		game._close_over()
		mp.set_process(false)
		mp._fly(Vector2(-20.0, 0), 0.016)
		mp.set_process(true)
		await _wait(10)
		game._choose("fight")
		await _wait(60)
		print("FIGHT kind ", e.encounter.get("kind", ""), " enemy ", e.encounter.get("enemy", ""), " battle ", game.battle != null)
		await _shot("events_3_blockade_fight")
		var rep_before: int = e.rep_of(str(blk.by))
		game._on_battle_end("won", {"hull": e.hull})
		await _wait(20)
		await _shot("events_4_blockade_broken")
		print("BROKEN now ", e.blockade().is_empty(), " rep by ", rep_before, " -> ", e.rep_of(str(blk.by)), " wins ", e.flags.get("r2_blk_wins", 0))
		game._close_over()
		await _wait(40)
		print("SHIPS after ", mp._blk_ships.size())
		# convoys: escort the first, raid the second
		var leads: Array = mp._traffic.filter(func(t): return t.lead and str(t.faction) != "")
		print("CONVOYS ", leads.map(func(t): return [t.cid, t.faction]))
		for i in 2:
			var t: Dictionary = leads[i]
			mp.set_process(false)
			mp.target = ""
			mp._convoy_near = ""
			e.ship_pos = t.pos + Vector2(8, 6)
			mp._fly(Vector2(-1.0, 0), 0.016)
			mp.set_process(true)
			await _wait(15)
			print("CONVOY enc ", e.encounter.get("kind", ""), " ", e.encounter.get("faction", ""))
			await _shot("events_5_convoy_card_%d" % i)
			var f := str(t.faction)
			var r0: int = e.rep_of(f)
			var c0: int = e.clean
			game._choose("escort" if i == 0 else "raid")
			await _wait(15)
			if not e.encounter.is_empty():
				game._close_over()
				game.show_battle()
				await _wait(40)
				await _shot("events_6_convoy_fight_%d" % i)
				game._on_battle_end("won", {"hull": e.hull})
				await _wait(15)
				await _shot("events_7_convoy_won_%d" % i)
			print("CONVOY ", "escort" if i == 0 else "raid", " rep ", r0, " -> ", e.rep_of(f), " clean ", c0, " -> ", e.clean, " cargo ", e.cargo, " saved ", e.flags.get("r2_convoy_saved", 0), " raided ", e.flags.get("r2_convoy_raided", 0))
			game._close_over()
			await _wait(10)
			print("AGAIN same day opens ", e.open_convoy(f, str(t.cid)))
		if backup != "":
			var pf2 := FileAccess.open(SAVE, FileAccess.WRITE)
			pf2.store_string(backup)
			pf2.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("space"):
		# plan step 6 (pass "space" after the folder): stations, the docking approach, a field, a wreck
		game.launch()
		await _wait(50)
		var mp = game.map
		print("SPACE view ", mp.get_script().resource_path.get_file(), " sites ", mp.sites.map(func(x): return [x.id, x.kind, Vector2i(x.pos)]), " traffic ", mp._traffic.size())
		await _shot("space_1_launch")
		var seen_plans := {}
		for w in e.worlds_in(e.sector):
			var plan := str(load("res://scripts/games/runner2/runner2_levels.gd").WORLD_PORT[w][0])
			if seen_plans.has(plan):
				continue
			seen_plans[plan] = true
			var stn: Node3D = mp._planets[w].station
			mp.set_process(false)
			mp._cam3.position = stn.position + Vector3(-14.0, 8.0, 30.0)
			mp._cam3.look_at(stn.position)
			await _wait(8)
			await _shot("space_2_station_" + plan)
			mp.set_process(true)
		# a field: fly there, cut ore
		var fld: Dictionary = mp.sites[0]
		e.launch()
		e.ship_pos = fld.pos + Vector2(20, 12)
		mp._heading = PI
		await _wait(30)
		mp._update_near()
		await _wait(10)
		await _shot("space_3_field")
		print("FIELD near ", mp.near_site.get("id", ""), " ready ", mp.site_ready(), " open ", game.site_open(fld))
		game._pad_a()
		await _wait(12)
		await _shot("space_4_cutting")
		if not mp._work.is_empty():
			mp._work.t = 99.0
		await _wait(12)
		await _shot("space_5_ore")
		print("ORE cargo ", e.cargo, " flag ", e.flags.get("r2_field_" + str(fld.id)))
		game._close_over()
		# a wreck
		var wr: Dictionary = mp.sites[2]
		e.ship_pos = wr.pos + Vector2(16, 10)
		await _wait(20)
		mp._update_near()
		await _wait(10)
		await _shot("space_6_wreck")
		game._pad_a()
		await _wait(8)
		if not mp._work.is_empty():
			mp._work.t = 99.0
		await _wait(12)
		await _shot("space_7_salvaged")
		print("WRECK open after ", game.site_open(wr), " dirty ", e.dirty, " cargo ", e.cargo, " hidden ", e.hidden)
		game._close_over()
		# the docking approach
		var tw: String = e.worlds_in(e.sector)[1]
		e.ship_pos = e.pos_of(tw) + Vector2(float(mp.D.WORLDS[tw].r) + 12.0, 0)
		await _wait(10)
		mp._update_near()
		print("DOCK near ", mp.near)
		game._pad_a()
		await _wait(6)
		mp._dock_t = mp.DOCK_SECS * 0.5
		await _wait(3)
		await _shot("space_8_docking")
		mp._dock_t = mp.DOCK_SECS
		await _wait(30)
		print("DOCKED loc ", e.loc, " walking ", game.walk != null)
		await _shot("space_9_docked")
		if backup != "":
			var pf := FileAccess.open(SAVE, FileAccess.WRITE)
			pf.store_string(backup)
			pf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("talk"):
		# plan step 5 (pass "talk" after the folder): the crew at their posts answer
		e.ship = "runner"
		e.tier = 2
		e.crew = [{"id": "C01", "loyalty": 50}, {"id": "C09", "loyalty": 20}]
		game.show_walk("ship")
		await _wait(40)
		print("TALK uses ", game.walk._uses.map(func(u): return str(u.id)).filter(func(x): return x.begins_with("talk")))
		game._on_used("talk1")
		await _wait(15)
		await _shot("talk_1")
		game._close_over()
		game._on_used("talk1")
		await _wait(15)
		await _shot("talk_2")
		game._close_over()
		game._on_used("talk2")
		await _wait(15)
		await _shot("talk_3_low")
		print("TALK loyalty ", e.crew[0].loyalty, " ", e.crew[1].loyalty, " count ", e.flags.get("r2_talk_C01"), " day flag ", e.flags.get("r2_talked_C01"), " day ", e.day)
		if backup != "":
			var kf := FileAccess.open(SAVE, FileAccess.WRITE)
			kf.store_string(backup)
			kf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("combat"):
		# plan step 4 (pass "combat" after the folder): the port's fish tank, the armourer, every gun in the
		# hand, the crew beside the captain, a grenade, and the bosses
		game.show_walk("port")
		await _wait(40)
		var wp = game.walk
		wp.set_process(false)
		for u in wp._uses:
			if str(u.id) == "tank":
				wp._cam.position = (u.pos as Vector3) + Vector3(0, 2.6, 6.0)
				wp._cam.look_at((u.pos as Vector3) + Vector3(0, 1.0, 0))
		await _wait(20)
		await _shot("combat_0_port_tank")
		for u in wp._uses:
			if str(u.id) == "arms":
				wp._cam.position = (u.pos as Vector3) + Vector3(0, 3.0, 7.0)
				wp._cam.look_at((u.pos as Vector3) + Vector3(0, 1.0, 0))
		await _wait(20)
		await _shot("combat_1_armourer")
		wp.set_process(true)
		game._on_used("arms")
		await _wait(20)
		await _shot("combat_2_arms_page")
		game.dock._buy_gun("scatter")
		game.dock._buy_nade()
		await _wait(10)
		await _shot("combat_3_arms_bought")
		print("ARMS ", e.flags.get("r2_guns"), " hand ", e.flags.get("r2_gun"), " nades ", e.flags.get("r2_nades"), " tanks ", wp._uses.filter(func(u): return str(u.id) == "tank").size())
		game.close_service()
		e.flags["r2_guns"] = ["scatter", "rifle", "lance"]
		e.flags["r2_nades"] = 3
		e.crew = [{"id": "C01", "loyalty": 50}, {"id": "C02", "loyalty": 50}]
		e.flags["r2_gun"] = "rifle"
		game.start_fight("gamma", 0, "story")
		await _wait(30)
		var wg = game.walk
		wg.hp_max = 100000.0     # the tool stands in the open: it must outlive the shots
		wg.hp = 100000.0
		wg.set_process(false)
		wg._play(wg._hero_anim, "shoot")
		wg._cam.position = wg._pos + Vector3(2.6, 1.7, 3.4)
		wg._cam.look_at(wg._pos + Vector3(0, 1.1, 0))
		await _wait(25)
		await _shot("combat_4_gun_rifle")
		wg.set_process(true)
		await _wait(20)
		await _shot("combat_5_start")
		# up the dock behind a crate, hold FIRE, change gun, throw
		wg._pos += Vector3(0, 0, -6.0)
		for f in wg._foes:
			f.awake = true
		Input.action_press("pad_a")
		await _wait(40)
		var before: String = wg.weapon
		wg.next_weapon()
		print("SWAP ", before, " -> ", wg.weapon, " foes ", wg.foes_left(), " cover ", wg._cover, " cover cells ", wg._cover_at.size())
		await _shot("combat_6_firing")
		wg.grenade()
		await _wait(20)
		await _shot("combat_7_grenade")
		print("FIGHT foes ", wg.foes_left(), " nades ", wg.grenades, " allies ", wg._allies.size(), " boss ", wg._boss != null, " boss hp ", wg._boss.hp, " charge ", wg._boss.charge)
		Input.action_release("pad_a")
		for lvl in ["office", "brig", "core"]:
			game.start_fight(lvl, 0, "story")
			await _wait(30)
			var wb = game.walk
			wb.hp_max = 100000.0
			wb.hp = 100000.0
			for f in wb._foes:
				f.awake = true
			var bp: Vector3 = wb._boss.pos
			wb.set_process(false)
			wb._cam.position = bp + Vector3(0, 4.5, 9.0)
			wb._cam.look_at(bp + Vector3(0, 1.4, 0))
			await _wait(25)
			await _shot("combat_8_boss_" + lvl)
		# a boss falls: the win is counted once
		var wk = game.walk
		wk.set_process(true)
		for f in wk._foes:
			if f.alive:
				wk._kill(f)
		await _wait(120)
		print("AFTER core flag ", e.flags.has("r2_core_clear"), " boss flag ", e.flags.has("r2_boss_core"), " nades ", e.flags.get("r2_nades"), " gun ", e.flags.get("r2_gun"))
		e.ship = "runner"
		e.tier = 4
		game.show_walk("ship")
		await _wait(40)
		print("CRUISER tank ", game.walk._uses.filter(func(u): return str(u.id) == "tank").size())
		e.tier = 3
		game.show_walk("ship")
		await _wait(40)
		print("CORVETTE tank ", game.walk._uses.filter(func(u): return str(u.id) == "tank").size())
		if backup != "":
			var cf := FileAccess.open(SAVE, FileAccess.WRITE)
			cf.store_string(backup)
			cf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("extras"):
		# the cat, the fish tank and a Ledger shard (pass "extras" after the folder)
		game.show_walk("ship")
		await _wait(40)
		var w1 = game.walk
		w1.set_process(false)
		for u in w1._uses:
			if str(u.id) == "tank":
				w1._cam.position = (u.pos as Vector3) + Vector3(-1.5, 2.6, 5.0)
				w1._cam.look_at((u.pos as Vector3) + Vector3(-1.5, 1.0, 0))
		await _wait(20)
		await _shot("extra_1_cat_tank")
		w1._hero.visible = false
		for u in w1._uses:
			if str(u.id) == "cat":
				w1._cam.position = (u.pos as Vector3) + Vector3(0.4, 1.3, 2.6)
				w1._cam.look_at((u.pos as Vector3) + Vector3(0, 0.35, 0))
		await _wait(20)
		await _shot("extra_2_cat")
		game.show_walk("port")
		await _wait(40)
		var w2 = game.walk
		w2.set_process(false)
		for u in w2._uses:
			if str(u.id) == "shard":
				w2._cam.position = (u.pos as Vector3) + Vector3(0, 4.0, 7.0)
				w2._cam.look_at((u.pos as Vector3) + Vector3(0, 0.6, 0))
		await _wait(20)
		await _shot("extra_3_shard")
		game._on_used("shard")
		game._on_used("cat")
		await _wait(20)
		await _shot("extra_4_shard_line")
		print("SHARDS ", game.shards_found(), " flag ", e.flags.has("r2_shard_" + e.loc), " cat ", e.flags.get("r2_cat"))
		if backup != "":
			var xf := FileAccess.open(SAVE, FileAccess.WRITE)
			xf.store_string(backup)
			xf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("ships"):
		# the decks of every hull (pass "ships" after the folder), parts and crew growing with the tier
		game.show_walk("ship")
		await _wait(45)
		await _shot("ship_0_moth")
		e.ship = "runner"
		var crew_ids := ["C01", "C02", "C03", "C05"]
		var spc := ["spc_ecm", "spc_tractor", "spc_nanites", "spc_veil"]
		for t in [1, 2, 3, 4]:
			e.tier = t
			var lv := str(mini(t, 3))
			e.modules = {"engine": "eng_" + lv, "cargo": "car_" + lv, "hidden": "hid_" + lv, "shields": "shd_" + lv, "weapons": "wpn_" + lv, "scanner": "scn_" + lv}
			e.specials = spc.slice(0, t)
			e.crew = []
			for i in t:
				e.crew.append({"id": crew_ids[i], "loyalty": 50})
			e.cargo = {"water": int(e.cargo_cap() * 0.25 * t)}
			game.show_walk("ship")
			await _wait(45)
			await _shot("ship_%d" % t)
			game.walk._pos += Vector3(0, 0, 12.0 + 4.0 * maxi(0, t - 2))
			await _wait(40)
			await _shot("ship_%d_aft" % t)
		if backup != "":
			var sf := FileAccess.open(SAVE, FileAccess.WRITE)
			sf.store_string(backup)
			sf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("camera"):
		# the free camera (pass "camera" after the folder): all four sides aboard, in a port and at home,
		# ("camera aboard" = the ship, home and a fight), real drags and keys, and a sweep that no angle anywhere puts the camera in a wall
		await _camera_run(e)
		if backup != "":
			var cf := FileAccess.open(SAVE, FileAccess.WRITE)
			cf.store_string(backup)
			cf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	if OS.get_cmdline_user_args().has("ports"):
		# the port of every world (pass "ports" after the folder; world ids after it = only those), then stop
		var worlds: Dictionary = load("res://scripts/games/runner2/runner2_data.gd").WORLDS
		var only: Array = Array(OS.get_cmdline_user_args()).slice(2)
		for id in worlds:
			if not only.is_empty() and not only.has(id):
				continue
			e.loc = id
			e.sector = str(worlds[id].sector)
			game.show_walk("port")
			await _wait(45)
			await _shot("port_" + str(id))
		if backup != "":
			var bf := FileAccess.open(SAVE, FileAccess.WRITE)
			bf.store_string(backup)
			bf.close()
		elif FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
		quit()
		return
	# walk towards the market corner
	game.walk._pos = Vector3(10.0, 0, 10.0)
	await _wait(30)
	await _shot("04_port_market_near")
	game.open_service("list")
	await _wait(20)
	await _shot("05_port_desk")
	game.open_service("market")
	await _wait(20)
	await _shot("06_market")
	game.dock._buy("water")
	game.dock._set_qty(5)
	game.dock._buy("food")
	await _wait(20)
	await _shot("07_market_bought")
	game.open_service("shipyard")
	await _wait(30)
	await _shot("08_shipyard_hull")
	for slot in ["engine", "weapons"]:
		game.dock.set_meta("slot", slot)
		game.dock.rebuild()
		await _wait(12)
		await _shot("09_shipyard_" + slot)
	game.open_service("jobs")
	await _wait(12)
	await _shot("10_jobs")
	game.close_service()
	game._on_used("ship")
	await _wait(40)
	await _shot("11_ship")
	game.walk._pos = Vector3(22.0, 0, 10.0)
	await _wait(30)
	await _shot("12_ship_bridge")
	game.open_computer()
	await _wait(10)
	await _shot("13_computer")
	game.close_computer()
	game.start_fight("deck", 300, "clean")
	await _wait(60)
	await _shot("14_fight_start")
	var w = game.walk
	Input.action_press("pad_a") if InputMap.has_action("pad_a") else null
	for i in 5:
		if not is_instance_valid(w):
			break   # the fight ended already
		w._pos = Vector3(30.0, 0, 22.0 - i * 2.0)
		await _wait(40)
	await _shot("15_fight")
	if InputMap.has_action("pad_a"):
		Input.action_release("pad_a")
	for f in (w._foes if is_instance_valid(w) else []):
		if f.alive:
			w._kill(f)
	await _wait(100)
	await _shot("16_fight_won")
	game._after_encounter()
	await _wait(10)
	game._on_used("ship")
	await _wait(20)
	game._on_used("helm")
	await _wait(40)
	await _shot("17_space")
	game.home.pause()
	await _wait(20)
	await _shot("18_pause")
	await _wait(3)
	if backup != "":
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit()

func _drag(from: Vector2, by: Vector2, touch: bool) -> void:
	for i in 12:
		var ev: InputEvent
		var at := from + by * float(clampi(i - 1, 0, 9)) / 9.0
		if i == 0 or i == 11:
			ev = InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
			ev.pressed = i == 0
			if touch:
				ev.index = 3
			else:
				ev.button_index = MOUSE_BUTTON_LEFT
		else:
			ev = InputEventScreenDrag.new() if touch else InputEventMouseMotion.new()
			ev.relative = by / 9.0 if i > 1 else Vector2.ZERO
			if touch:
				ev.index = 3
		ev.position = at
		root.push_input(ev, true)
		await process_frame

func _sweep(tag: String) -> void:
	var w = game.walk
	var bad := 0
	var n := 0
	var near := 0
	var low := 99.0
	w.set_process(false)
	var keep := [w._pos, w._cam_yaw, w._cam_pitch]
	for y in w._map.size():
		for x in String(w._map[y]).length():
			for o in [Vector3.ZERO, Vector3(-1.4, 0, -1.4), Vector3(1.4, 0, 1.4)]:
				var p: Vector3 = w._cell_pos(x, y) + o
				if not w._free_at(p):
					continue
				w._pos = p
				for yi in 8:
					for pitch in [-0.25, 0.24, 0.9]:
						w._cam_yaw = TAU * yi / 8.0 + 0.1
						w._cam_pitch = pitch
						w._cam_at = p + Vector3(0, w.CAM_EYE, 0)
						w._cam_d = 99.0
						w._place_cam(1.0)
						n += 1
						if w._cam_blocked(w._cam.position):
							bad += 1
						if w._cam_d < 0.75:
							near += 1
						low = minf(low, w._cam_d)
	w._pos = keep[0]
	w._cam_yaw = keep[1]
	w._cam_pitch = keep[2]
	w.set_process(true)
	print("SWEEP ", tag, " views ", n, " in a wall ", bad, " squeezed ", near, " nearest ", snappedf(low, 0.01), " walls high ", snappedf(w._wall_top, 0.01), " solids ", w._solid.size())

func _sides(tag: String) -> void:
	for i in 4:
		game.walk._cam_yaw = PI / 2.0 * i
		await _wait(25)
		await _shot("%s_%d" % [tag, i * 90])
	game.walk._cam_yaw = 0.0

func _camera_run(e) -> void:
	if OS.get_cmdline_user_args().has("aboard"):
		await _camera_aboard(e)
		return
	game.show_walk("port")
	await _wait(40)
	var w = game.walk
	await _drag(Vector2(640, 330), Vector2(180, 0), false)
	print("MOUSE drag yaw ", snappedf(w._cam_yaw, 0.01), " finger left ", w._look)
	w._cam_yaw = 0.0
	await _drag(Vector2(640, 330), Vector2(-180, 40), true)
	print("TOUCH drag yaw ", snappedf(w._cam_yaw, 0.01), " pitch ", snappedf(w._cam_pitch, 0.01))
	w._cam_pitch = w.CAM_PITCH
	w._cam_yaw = PI / 2.0
	var p0: Vector3 = w._pos
	Input.action_press("pad_move_up")
	await _wait(15)
	Input.action_release("pad_move_up")
	print("WALK away from the camera at 90 deg ", ((w._pos - p0) as Vector3).normalized().snapped(Vector3.ONE * 0.01), " (want -1, 0, 0)")
	w._cam_yaw = 0.0
	Input.action_press("pad_aim_right")
	await _wait(20)
	Input.action_release("pad_aim_right")
	print("RIGHT stick yaw ", snappedf(w._cam_yaw, 0.01))
	# a tap on the thing in reach uses it
	var u: Dictionary = w._uses[0]
	w._cam_yaw = 0.0
	w._pos = (u.pos as Vector3) + Vector3(0, 0, 3.0)
	await _wait(30)
	await _shot("camera_reach")
	var hit := []
	var cb := func(id): hit.append(id)
	w.used.disconnect(game._on_used)
	w.used.connect(cb)
	await _drag(w._cam.unproject_position((u.pos as Vector3) + Vector3(0, 1, 0)), Vector2.ZERO, true)
	print("TAP near ", w.near_id(), " used ", hit)
	_sweep("port")
	game.show_walk("port")
	await _wait(30)
	await _sides("camera_port")

func _camera_aboard(e) -> void:
	if OS.get_cmdline_user_args().has("fights"):
		for k in ["wreck", "deck", "gamma", "brig"]:
			game.show_walk(k)
			game.walk.hp = 9999.0
			game.walk.hp_max = 9999.0
			await _wait(25)
			await _shot("camera_" + k)
			_sweep(k)
		return
	game.show_walk("ship")
	await _wait(30)
	_sweep("moth")
	await _sides("camera_moth")
	e.ship = "runner"
	for t in [1, 4]:
		e.tier = t
		e.crew = [{"id": "C01", "loyalty": 50}, {"id": "C09", "loyalty": 50}]
		game.show_walk("ship")
		await _wait(30)
		_sweep("runner %d" % t)
		await _sides("camera_runner%d" % t)
	game.show_walk("home")
	await _wait(30)
	_sweep("home")
	await _shot("camera_home")
	game.start_fight("wreck", 300, "clean")
	await _wait(40)
	await _shot("camera_wreck")
	_sweep("wreck")

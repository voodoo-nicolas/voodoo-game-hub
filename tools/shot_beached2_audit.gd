extends SceneTree

## Dec-2026 audit pictures of Beached 2: plays the opening story step by step in a real window and saves,
## for every step, one picture of the goal marker ("<nn>_<step>_a") and one of her doing it ("..._b").
##   godot --path . --resolution 1280x720 --rendering-method forward_plus --audio-driver Dummy \
##       --script res://tools/shot_beached2_audit.gd -- <out_dir> [story|panels|scenery|quick]   (quick = the story without pictures, also --headless)  [luck seed]
## Run it on a throwaway user folder (APPDATA=<temp dir>): it starts a new island and so DELETES
## user://beached2_save.json (STANDARDS 20.2).

var out_dir := ""
var game: Control
var mode := "story"
var _n := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://beached2_audit"
	mode = args[1] if args.size() > 1 else "story"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()

func _shot(name: String) -> void:
	if mode == "quick":
		return
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _fill() -> void:
	var e = game.engine
	e.bars = {"hp": 95.0, "food": 80.0, "water": 75.0, "energy": 90.0}

## Jumps the island clock forward to local `h` o'clock.
func _hour(h: float) -> void:
	var e = game.engine
	game.clock_offset += e.next_hour(h) - e.t
	game.catch_up(false)
	game._close_panel()
	_fill()

func _finish() -> void:
	var guard := 0
	while (not game.engine.queue.is_empty() or not game.engine.sleep.is_empty()) and guard < 40:
		guard += 1
		game.hurry()
		_fill()
		await _wait(2)

## One step of the story: the marker picture, then her at work, then the job is finished.
func _step(kind: String, target: String, shots := true) -> void:
	var e = game.engine
	var c = game.world.castaway
	var sid := str(e.tut_step().get("id", "free"))
	_n += 1
	var tag := "%02d_%s_%s" % [_n, sid, kind if target == "" else kind + "_" + target]
	if shots:
		await _wait(20)
		await _shot(tag + "_a")
	if kind == "sleep":
		game._try("sleep", target)
	else:
		game._try(kind, target)
	if e.queue.is_empty() and e.sleep.is_empty():
		print("NOT QUEUED ", tag, ": ", e.action_block(kind, target), " | carries ", e.slots)
		return
	await _wait(3)
	var spot: Vector2 = game._stand_spot(kind, target) if kind != "sleep" else game._bed_spot(target)
	if c.position.distance_to(spot) > 160.0:      # a short real walk, not the whole beach
		c.position = spot + (c.position - spot).normalized() * 150.0
	if shots and mode != "quick":
		var tries := 0      # until she is there and working (the job's clock waits while she walks)
		while tries < 500 and (c.position.distance_to(spot) > 4.0 or c.walking):
			tries += 1
			await process_frame
		await _wait(14)
		await _shot(tag + "_b")
		print("AT ", tag, " pos ", c.position, " stand ", spot, " pose ", c.pose, " job ", c.job, " anim ", c._mix_clip if c._mix else c._anim)
	await _finish()

func _ack() -> void:
	game.engine.tut_ack()
	game.after_change()
	await _wait(4)

func _run() -> void:
	await _wait(3)
	set_meta("intro_left_beached2", Time.get_ticks_msec() + 3600000)      # no intro film over the pictures
	change_scene_to_file("res://scenes/games/beached2/beached2.tscn")
	await _wait(30)
	game = current_scene
	game.auto_pause = false
	if game.get("cloud") != null and game.cloud:      # never the signed-in player's island (LESSONS: cut the cloud node)
		game.cloud.queue_free()
		game.cloud = null
	await _shot("00_landing")
	game.home.start_mode(game.home.cfg["modes"][0])
	await _wait(12)
	await _shot("00b_name")
	var np = game.get_node_or_null("NamePicker")
	if np:
		np.queue_free()
	game._start_island("Robin", "female5")
	await _wait(20)
	game._drop_load_cover()
	game.world.auto_quality = false
	game.world._set_quality(0)
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	game.engine.hemisphere = "south"
	_hour(10.0)
	await _wait(30)
	print("MIX ", game.world.castaway._mix, " TOON ", game.world.castaway._toon)
	match mode:
		"panels":
			await _panels()
		"scenery":
			await _scenery()
		_:
			await _story()
	print("BAG ", game.engine.slots.size(), " kinds, ground ", game.engine.ground, " tut ", game.engine.tut_step().get("id", ""), " ", game.engine.slots.map(func(s): return s.id))
	print("DONE")
	quit()

func _story() -> void:
	var e = game.engine
	var args := OS.get_cmdline_user_args()
	if args.size() > 2:      # the same finds every time
		e.rng.seed = int(args[2])
	await _shot("01_start")
	e.tut_event("walk")
	e.tut_event("ab")
	game.after_change()
	await _step("haul", "crate")
	e.tut_event("bag")
	game.after_change()
	for i in 3:
		await _step("gather", "stones", i == 0)
	for i in 2:
		await _step("gather", "sticks", i == 0)
	await _step("gather", "dry_fronds")
	await _step("craft", "spark_kit")
	await _step("craft", "campfire")
	for i in 3:
		await _step("gather", "fronds", i == 0)
	await _step("craft", "frond_bed")
	await _step("sleep", "frond_bed")
	_hour(10.5)
	await _shot("%02d_card_water" % _n)
	await _ack()
	for lk in ["w_rocks", "w_jungle", "w_palm"]:
		await _step("look", lk)
	await _step("shake", "E")
	e.consume("coconut")
	game.after_change()
	await _ack()
	for lk in ["f_crabs", "f_weed", "f_fish"]:
		await _step("look", lk)
	await _step("gather", "bamboo")
	await _step("craft", "bamboo_pole")
	await _step("craft", "bamboo_fishing_pole")
	await _step("fish", "")
	await _step("craft", "cook_fish")
	e.consume("fish_cooked")
	game.after_change()
	await _ack()
	await _step("haul", "sailcloth")
	await _step("craft", "hammock")
	await _step("sleep", "hammock")
	_hour(11.0)
	for i in 3:
		await _ack()
	e.tut_event("journal")
	game.after_change()
	await _step("gather", "stones")
	await _step("gather", "sticks")
	await _step("craft", "stone_axe")
	await _step("chop", "F")
	await _step("craft", "crafting_stump")
	await _step("dismantle", "frond_bed")
	var guard := 0
	while str(e.tut_step().get("id", "")) == "roof" and guard < 12:
		guard += 1
		await _step("gather", "fronds" if e.count("frond") < 20 else "sticks", guard == 1)
	await _step("craft", "frond_shelter")
	await _step("sleep", "frond_shelter")
	_hour(10.0)
	await _wait(30)
	await _shot("99_after_opening")

## Every in-game screen, for the box count and the text check.
func _panels() -> void:
	var e = game.engine
	await _shot("p01_hud_start")
	e.tut_event("walk")
	e.tut_event("ab")
	game.after_change()
	await _step("haul", "crate", false)
	game._open_bag()
	await _wait(12)
	await _shot("p02_bag")
	game._close_panel()
	e.tut_event("bag")
	for pair in [["stone", 12], ["stick", 12], ["dry_frond", 2], ["frond", 22]]:
		e.debug_give(pair[0], pair[1])
	game.after_change()
	game._open_craft()
	await _wait(12)
	await _shot("p03_craft_opening")
	game._close_panel()
	game._johnny_menu(game.world.to_screen(game.world.castaway.position, 1.4))
	await _wait(12)
	await _shot("p04_her_menu")
	game._close_popup()
	game._palm_menu("E", game.get_viewport_rect().size * 0.5)
	await _wait(12)
	await _shot("p05_palm_menu")
	game._close_popup()
	game._pause()
	await _wait(20)
	await _shot("p06_pause")
	game.home.resume_play()
	await _wait(10)
	# past the opening: the whole HUD, a fuller bag, the craft list and the journal
	e.tut = -1
	e.quest = "T14"
	for pair in [["rope", 6], ["coconut", 3], ["fish", 2], ["shell", 4], ["bamboo", 3], ["trunk", 1], ["plank", 2], ["nail", 3], ["cloth_scrap", 2]]:
		e.debug_give(pair[0], pair[1])
	e.add("stone_axe", 1)
	e.structures["campfire"] = {"built": e.t, "fuel_until": e.t + 30 * 3600.0}
	e.structures["crafting_stump"] = {"built": e.t}
	e.structures["hammock"] = {"built": e.t}
	game.after_change()
	game._apply_tut()
	await _wait(20)
	await _shot("p07_hud_full")
	game._open_bag()
	await _wait(12)
	await _shot("p08_bag_full")
	game._item_menu("coconut")
	await _wait(12)
	await _shot("p09_item_menu")
	game._close_popup()
	game._close_panel()
	game._open_craft()
	await _wait(12)
	await _shot("p10_craft_full")
	game._close_panel()
	game._open_journal()
	await _wait(12)
	await _shot("p11_journal")
	game._close_panel()
	game._structure_menu("campfire", game.get_viewport_rect().size * 0.5)
	await _wait(12)
	await _shot("p12_fire_menu")
	game._close_popup()
	game._pastimes_menu()
	await _wait(12)
	await _shot("p13_pastimes")
	game._close_popup()

## The island from all round, at four times of day.
func _scenery() -> void:
	var w = game.world
	var e = game.engine
	e.tut = -1
	game.after_change()
	game._apply_tut()
	for v in [["s01_camp", Vector2(0, 200), 0.0, 0.34, 9.0], ["s02_west", Vector2(-900, 100), 0.9, 0.3, 11.0],
			["s03_east", Vector2(1100, 150), -0.9, 0.3, 11.0], ["s04_jungle", Vector2(100, -600), 0.0, 0.25, 10.0],
			["s05_from_back", Vector2(0, -300), 3.1, 0.4, 14.0], ["s06_shore_low", Vector2(-300, 520), 0.5, 0.12, 7.0],
			["s07_top", Vector2(0, 0), 0.0, 1.2, 16.0]]:
		w.castaway.position = v[1]
		w.cam_yaw = float(v[2])
		w.cam_pitch = float(v[3])
		w.cam_dist = float(v[4])
		w._cam_foc = Vector3.INF
		await _wait(50)
		await _shot(str(v[0]))
	w.cam_free = true
	w.cam.position = Vector3(0, 46, 36)
	w.cam.look_at(Vector3(0, 0, -6))
	await _wait(10)
	await _shot("s08_overview")
	w.cam.position = Vector3(0, 80, -6.9)
	w.cam.look_at(Vector3(0, 0, -7))
	await _wait(10)
	await _shot("s09_plan")
	w.cam_free = false
	w.castaway.position = Vector2(-200, 300)
	w.cam_yaw = 0.3
	w.cam_pitch = 0.3
	w.cam_dist = 10.0
	for h in [6.4, 18.3, 21.5]:
		_hour(h)
		await _wait(40)
		await _shot("s10_hour_%02d" % int(h))
	e.weather = "storm"
	_hour(13.0)
	await _wait(40)
	await _shot("s11_storm")

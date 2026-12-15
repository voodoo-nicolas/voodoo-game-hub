extends SceneTree

## Plays Beached 2 in a real window and saves screenshots (needs a window, not --headless):
##   godot --path . --resolution 1280x720 --script res://tools/shot_beached2.gd -- <out_dir> [locale]
## For a phone shape use e.g. --resolution 1170x540. Writes user://beached2_save.json and
## user://beached2_debug.json; the owner's real ones are backed up and put back.

const FILES := ["user://beached2_save.json", "user://beached2_debug.json"]

var out_dir := ""
var game: Control
var _locale := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://beached2_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_locale = args[1] if args.size() > 1 else ""
	_run()

func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

## Jumps the island clock forward to local `h` o'clock (as away time, like the debug panel does).
func _hour(h: float) -> void:
	var e = game.engine
	game.clock_offset += e.next_hour(h) - e.t
	game.catch_up(false)
	game._close_panel()
	e.bars = {"hp": 90.0, "food": 70.0, "water": 65.0, "energy": 80.0}
	if game.home.pause_overlay.visible:
		game.home.resume_play()

func _run() -> void:
	var backup := {}
	for f in FILES:
		if FileAccess.file_exists(f):
			backup[f] = FileAccess.get_file_as_string(f)
			DirAccess.remove_absolute(f)
	await _wait(3)
	var lang := root.get_node_or_null("/root/Lang")
	if _locale != "" and lang and lang.has_method("_apply"):
		lang._apply(_locale)   # this session only
	set_meta("intro_left_beached2", Time.get_ticks_msec())      # no intro film over the screenshots
	change_scene_to_file("res://scenes/games/beached2/beached2.tscn")
	await _wait(25)
	game = current_scene
	game.auto_pause = false
	await _shot("00_landing")
	game.home.start_mode(game.home.cfg["modes"][0])
	await _wait(10)
	await _shot("00b_look_picker")
	var picker = game.get_node_or_null("LookPicker")
	if picker:
		game._on_look_picked(picker, "female3", game._new_island_look)
		await _wait(10)
		await _shot("00c_name_picker")
		var np = game.get_node_or_null("NamePicker")
		if np:
			np.queue_free()
		game._start_island("Robin", "female3")
	if game.world:
		game.world.auto_quality = false      # screenshots show the full picture
		game.world._set_quality(0)
	await _wait(10)
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	game.engine.hemisphere = "south"
	_hour(10.0)
	game.engine.bars = {"hp": 100.0, "food": 80.0, "water": 70.0, "energy": 90.0}
	await _wait(10)
	await _shot("01_morning_day1")
	var e = game.engine
	e.tap_johnny()
	game._handle_events(e.pop_events())
	game._johnny_menu(Vector2(640, 400))
	await _shot("02_johnny_menu")
	game._close_popup()
	for id in ["crate", "barrel", "sailcloth"]:
		game._try("haul", id)
	await _wait(30)
	await _shot("03_queue_walk")
	game.hurry()
	game.hurry()
	game.hurry()
	await _wait(5)
	for pair in [["stick", 20], ["stone", 20], ["frond", 30], ["dry_frond", 5], ["rope", 12], ["trunk", 2]]:
		e.debug_give(pair[0], pair[1])
	e.add("spark_kit", 1)
	e.fire_fails = 3
	for r in ["campfire", "hammock", "frond_shelter", "crafting_stump"]:
		e.enqueue("craft", r)
		game.hurry()
	e.add("stone_axe", 1)
	e.enqueue("chop", "C")
	game.hurry()
	e.structures.campfire.fuel_until = e.t + 30 * 3600.0
	game.after_change()
	await _wait(10)
	await _shot("04_camp_built")
	for r in ["tent", "water_still", "rain_catcher", "drying_rack", "frond_bed"]:
		e.unlocked.append(r)
		e.discovered.append(r)
		e.structures[r] = {"built": e.t}
	game.after_change()
	await _wait(5)
	await _shot("06e_full_camp")
	e.structures.erase("frond_bed")
	e.start_sleep("hammock", 2.0)
	game.after_change()
	await _wait(5)
	await _shot("06f_hammock")
	e.wake()
	game.after_change()
	for h in [18.2, 21.0, 6.5]:
		_hour(h)
		e.structures.campfire.fuel_until = e.t + 30 * 3600.0
		await _wait(20)
		await _shot("07_sky_%02d%02d" % [int(h), int(fmod(h, 1.0) * 60)])
	e.weather = "storm"
	_hour(12.0)
	await _wait(20)
	await _shot("08_storm_noon")
	e.weather = "clear"
	_hour(11.0)
	for r in game.D.CAMP.keys():      # every structure and Grand Project at once: the model for each
		if not e.structures.has(r):
			e.structures[r] = {"built": e.t}
	game.after_change()
	await _wait(20)
	await _shot("09_everything_built")
	game.world.cam_free = true       # the whole island from high up
	game.world.cam.position = Vector3(0, 42, 34)
	game.world.cam.look_at(Vector3(0, 0, -5))
	await _wait(10)
	await _shot("09b_island_overview")
	for v in [["09c_raft", "raft_section"], ["09d_radio", "coconut_radio"]]:      # close-ups of single structures
		var sp: Vector2 = game.D.CAMP[v[1]].pos
		var at: Vector3 = game.world.to3(sp, 0.6)
		game.world.cam.position = at + Vector3(2.5, 2.6, 5.0)
		game.world.cam.look_at(at)
		await _wait(8)
		await _shot(v[0])
	game.world.cam.position = Vector3(-27.5, 4.0, 24.0)
	game.world.cam.look_at(Vector3(-27.5, 0.3, 12.5))
	await _wait(8)
	await _shot("09e_lifeboat")
	game.world.cam_free = false
	for x in [-1200.0, -900.0, -300.0, 300.0, 700.0, 1300.0]:
		game.world.castaway.position = Vector2(x, 200.0)
		await _wait(40)
		await _shot("10_walk_%d" % int(x))
	game.world.castaway.position = Vector2(-560.0, 560.0)
	e.add("fishing_pole", 1)
	game._try("fish", "")
	await _wait(60)
	await _shot("11_fishing")
	game._set_voodoo(true)
	_hour(22.0)
	await _wait(20)
	await _shot("12_skull_night")
	for f in FILES:
		if backup.has(f):
			var fa := FileAccess.open(f, FileAccess.WRITE)
			fa.store_string(backup[f])
		elif FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	quit()

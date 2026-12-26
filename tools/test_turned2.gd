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
	_test_tuning_keys()
	_test_engine()
	_test_dialogue_runner()
	_test_words()
	await _test_chapters()
	print("turned2: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)

func _until(cond: Callable, frames: int = 900) -> bool:
	for i in frames:
		if cond.call():
			return true
		await process_frame
	return false

## The hub's Spanish file has every line of the story.
func _test_words() -> void:
	var es: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/i18n/es.json"))
	var words: Array = []
	for d in [Text.DIALOGUE, Text.INNER, Text.MISSIONS, Text.SPEAKERS, Text.PLACES]:
		for k in d:
			if d[k] is String:
				words.append(d[k])
	for id in Text.ITEMS:
		words += [Text.ITEMS[id]["name"], Text.ITEMS[id]["desc"]]
	const SAME := ["Vellmoor"]                                   # a made-up name, the same in every language
	var gone: Array = words.filter(func(w): return str(w) != "" and not es.has(w) and not w in SAME)
	check(gone.is_empty(), "%d of %d lines have no Spanish, first: %s" % [gone.size(), words.size(), str(gone.slice(0, 3))])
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
	for c in world.CHAPTERS:
		world.jump_to(c)
		var place: String = world.CHAPTERS[c][0]
		check(await _until(func(): return world.area.id == place and world.mode in ["play", "dialogue"]), "chapter %s starts in %s" % [c, place])
		for i in 4:
			await physics_frame
		check(world.area.is_free(world.player.position, 0.27), "chapter %s: she stands free" % c)
		check(world.engine.mission != "", "chapter %s has a mission" % c)
		world.engine.pos = Vector2(world.player.position.x, world.player.position.z)
		world.save_game()
		var was := [world.area.id, world.engine.mission, world.engine.items.duplicate(), world.engine.flags.size()]
		var at: Vector3 = world.player.position
		check(world.resume(), "chapter %s: resumes" % c)
		check(world.area.id == was[0] and world.engine.mission == was[1] and world.engine.items == was[2] and world.engine.flags.size() >= was[3],
			"chapter %s: the same place, mission and things after Resume" % c)
		check(Vector2(at.x - world.player.position.x, at.z - world.player.position.z).length() < 0.6, "chapter %s: the same spot after Resume" % c)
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
	check(world._her_id == "you", "she has left the coat at home by the night road")
	await _test_esc()
	world.discard = true
	game.queue_free()
	await process_frame
	Save.clear()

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


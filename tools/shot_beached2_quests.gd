extends SceneTree

## Beached (id beached2): a player who only ever follows the glow. Starts a new island in the real game, and at every step
## asks the game what glows (`_find_goals`), checks that each of those really is on the island, in the bag or can be made,
## does that and nothing else, until the story is over. Fails when a step has nothing glowing, a glow with nothing under
## it, or a glow that does not help. Prints the island time each step took. Pictures of a few on the way.
##   -- <out_dir> [view: story | zoo | odd | jobs | lapse]      (started by tools/look_beached2.py's runner on a hidden desktop)
## "lapse": how many real seconds the story's own waits take. "jobs": her at every kind of work, with the clip she plays. "zoo": a picture of every animal; "odd": the easter eggs, the notices, the journal.

var out_dir := ""
var game: Control
var fails := 0
var finished := false
const PICS := ["crate", "pebbles", "fire", "shake", "catch", "T14", "T10", "T15", "T16", "T20"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this user folder is signed in")
		quit(1)
		return
	_run(args[1] if args.size() > 1 else "story")

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await _wait(3)
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.92)

func bad(text: String) -> void:
	fails += 1
	print("LOOK FAIL: ", text)

func _run(what: String) -> void:
	await _wait(3)
	set_meta("intro_left_beached2", Time.get_ticks_msec() + 3600000)
	change_scene_to_file("res://scenes/games/beached2/beached2.tscn")
	await _wait(12)
	game = current_scene
	game.auto_pause = false
	game.tree_exiting.connect(func():
		if not finished:
			print("LOOK FAIL: the game's scene went away: ", get_stack()))
	if game.get("cloud") != null and game.cloud:
		game.cloud.queue_free()
		game.cloud = null
	game.home.start_mode(game.home.cfg["modes"][0])
	await _wait(6)
	var np = game.get_node_or_null("NamePicker")
	if np:
		np.queue_free()
	game._start_island("Robin", "female5")
	await _wait(8)
	game._drop_load_cover()
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	await _wait(3)
	print("LOOK castaway: mixamo body %s, %d clips" % [game.world.castaway._mix, game.world.castaway._ap.get_animation_list().size()])
	if what == "story":
		await _story()
	elif what == "zoo":
		await _zoo()
	elif what == "lapse":
		await _lapse()
	elif what == "jobs":
		await _jobs()
	else:
		await _odd()
	print("LOOK done, %d failed" % fails)
	finished = true
	quit(1 if fails > 0 else 0)

# ---------------------------------------------------------------- the story

## Plays the queue (and any sleep) to its end, the game's own clock along with it.
func _play_on() -> void:
	var e = game.engine
	var g := 0
	while (not e.queue.is_empty() or not e.sleep.is_empty()) and g < 400:
		g += 1
		e.advance(e.t + 300.0, true)
		for k in ["energy", "food", "water", "hp"]:
			e.bars[k] = maxf(e.bars[k], 70.0)
	game.clock_offset = e.t - Time.get_unix_time_from_system()
	game._handle_events(e.pop_events())
	game._close_panel()
	game.after_change()

func _do(goal: String) -> String:
	var e = game.engine
	var id := goal.get_slice(":", 1)
	var st := str(e.tut_step().get("id", ""))
	match goal.get_slice(":", 0):
		"spot":
			return e.enqueue("gather", id)
		"palm":
			var chop: bool = e.count("stone_axe") > 0 and st != "shake" and game._source_marks("trunk").has(goal) and not game._source_marks("coconut") == game._goals
			return e.enqueue("chop" if chop else "shake", id)
		"debris":
			return e.enqueue("haul", id)
		"shore":
			return e.enqueue("shore", "")
		"shallows":
			return e.enqueue("fish" if e.count("fishing_pole") > 0 else "spear", "")
		"look":
			return e.enqueue("look", id)
		"bag":
			var bags: Array = game._bag_goals()
			if bags.size() >= 2:
				var r: Dictionary = e.combine(bags[0], bags[1])
				return "" if not r.is_empty() else "combining told nothing"
			return e.consume(id) if e.count(id) > 0 else "glows in the bag but is not there"
		"craft":
			if game._craft_goal == "":
				return "the craft button glows without a recipe"
			if e.craft_visible_list().filter(func(r): return str(r.id) == game._craft_goal).is_empty():
				return "recipe %s is not in the craft list" % game._craft_goal
			return e.enqueue("craft", game._craft_goal)
		"johnny":
			if e.quest == "T01":
				e.tap_johnny()
				return ""
			return e.start_nap() if e.quest == "T11" else e.enqueue("sleep", "sand")
		"structure":
			match id:
				"campfire":
					if e.fire_state() == "dead":
						return e.enqueue("light", "")
					return e.enqueue("craft", "cook_fish")
				"garden_plot":
					if e.garden_state() == "growing":
						e.advance(float(e.structures.garden_plot.ready) + 1.0, true)
						return ""
					return e.enqueue("harvest" if e.garden_state() == "ready" else "plant", "")
				"fish_trap":
					return e.enqueue("empty_trap", "")
				"crafting_stump":
					return e.enqueue("tally", "")
				_:
					if st == "take_bed":
						return e.enqueue("dismantle", id)
					if e.quest == "T11":
						return e.start_nap()
					return e.enqueue("sleep", id)
	return "no idea what to do with " + goal

func _story() -> void:
	var e = game.engine
	var last := "?"
	var since: float = e.t
	var tries := 0
	var total := 0
	var seen := {}
	var story_from: float = e.t
	while total < 500:
		total += 1
		var st: Dictionary = e.tut_step()
		var step := str(st.get("id", "")) if not st.is_empty() else str(e.quest)
		if step != last:
			if last != "?":
				print("LOOK step %-14s %5.0f island minutes, %d moves" % [last, (e.t - since) / 60.0, tries])
			last = step
			since = e.t
			tries = 0
		if step == "":
			break
		tries += 1
		if tries > 45:
			bad("step %s: 45 moves on the glow and still not done (%s)" % [step, str(game._goals)])
			break
		if not st.is_empty():
			if st.get("card", false):
				e.tut_ack()
				continue
			var hud: Dictionary = {"walk": "walk", "buttons": "ab", "bag": "bag", "journal": "journal"}
			if hud.has(step):
				e.tut_event(hud[step])
				continue
		game._goals_at = -1000
		var goals: Array = game._objective_ids()
		if goals.is_empty():
			bad("step %s: nothing glows" % step)
			break
		# what glows has to be there. A short look at the real frame: the rim on it, arrow and ring over it
		if not seen.has(step + str(goals)):
			seen[step + str(goals)] = true
			game._update_marks()
			await _wait(2)
			for g in goals:
				var kind := str(g).get_slice(":", 0)
				if kind in ["craft", "bag"]:
					continue
				if kind == "look":
					if not game.world._looks[str(g).get_slice(":", 1)].visible:
						bad("step %s: %s has no ring" % [step, g])
					continue
				if kind != "shallows":
					var n: Node3D = game.world._node_of(str(g))
					if n == null or not n.is_visible_in_tree():
						bad("step %s: %s glows but there is nothing to see" % [step, g])
					elif not game.world._rimmed.has(n):
						bad("step %s: %s has no glow" % [step, g])
			var on_land := goals.filter(func(g): return not str(g).get_slice(":", 0) in ["craft", "bag"]).size()
			if on_land > 0 and game.world.mark_points().is_empty():
				bad("step %s: no arrow (%s)" % [step, str(goals)])
			if step in PICS and not seen.has("pic" + step):
				seen["pic" + step] = true
				await _wait(12)
				await _shot("q_" + step)
				if "craft" in goals:
					game._open_craft()
					await _wait(6)
					await _shot("q_%s_craft" % step)
					game._close_panel()
		var why := _do(str(goals[0]))
		if why != "":
			bad("step %s: %s -> %s" % [step, goals[0], why])
			break
		_play_on()
	print("LOOK the whole story took %.1f island hours" % ((e.t - story_from) / 3600.0))
	print("LOOK quests done: ", e.quests_done if "quests_done" in e else "")

# ---------------------------------------------------------------- the animals

func _settle(hour: float, weather := "clear") -> void:
	var e = game.engine
	e.tut = -1
	e.quest = ""
	e.weather_auto = false
	game.clock_offset += e.next_hour(hour) - e.t
	game.catch_up(false)
	e.sleep = {}
	e.queue.clear()
	e.weather = weather
	e.bars = {"hp": 95.0, "food": 80.0, "water": 75.0, "energy": 90.0}
	game._apply_tut()
	game.after_change()
	game._close_panel()
	game.world.sync()
	await _wait(8)

## Camera `off` from `at`, looking at it.
func _look(at: Vector3, off: Vector3) -> void:
	game.world.cam_free = true
	game.world.cam.position = at + off
	game.world.cam.look_at(at)

func _zoo() -> void:
	await _settle(10.0)
	var wl = game.world.nature.wildlife
	var w = game.world
	w.castaway.position = Vector2(0, -100)
	for s in wl._schools:
		print("LOOK school %s at %s, ground %.2f, sea %.2f" % [s.def.m, s.at, wl._ground(s.at.x, s.at.z), wl._sea_y()])
	wl._whale.next = 0.0
	wl._duck_x = 4.0
	wl.tick(0.01, 1.0, "clear")
	for i in wl._schools.size():
		_look(wl._schools[i].at, Vector3(0.4, 1.9, -2.2))
		await _shot("zoo_fish%d" % i)
	for v in [["turtle", wl._turtle.n, Vector3(0.9, 1.3, -1.3)], ["ray", wl._ray_fish.n, Vector3(0.5, 1.7, -1.3)], ["toucan", wl._toucan.n, Vector3(1.1, 0.4, 1.3)], ["hummer", wl._hummers[0].n, Vector3(0.5, 0.2, 0.7)],
			["piper", wl._pipers[1].n, Vector3(1.2, 0.7, -1.4)], ["flamingo", wl._flamingos[1].n, Vector3(3.2, 1.6, 2.2)], ["hermit", wl._hermits[0].n, Vector3(0.5, 0.5, 0.8)], ["can", wl._hermits[2].n, Vector3(0.5, 0.5, 0.8)],
			["pelican", wl._pelicans[0].n, Vector3(2.0, 1.0, -2.6)], ["shark", wl._shark, Vector3(1.0, 2.4, -5.0)], ["gary", wl.gary, Vector3(0.5, 0.5, 1.5)], ["duck", wl.duck, Vector3(0.7, 0.7, -1.3)], ["whale", wl._whale.n, Vector3(6, 7, -24)]]:
		_look(v[1].position, v[2])
		await _wait(2)
		await _wait(1)
		for k in 3:      # quick ones: aim again right before the picture
			_look(v[1].position, v[2])
			await _wait(1)
		root.get_texture().get_image().save_jpg(out_dir.path_join("zoo_" + str(v[0]) + ".jpg"), 0.92)
	w.cam_free = false
	w.castaway.position = Vector2(-60, 500)
	w.cam_yaw = 3.1
	w.cam_pitch = 0.35
	w.cam_dist = 6.0
	w._cam_foc = Vector3.INF
	await _wait(20)
	await _shot("zoo_view")
	for part in [["fish", func(): wl._fish_tick(0.016, true)], ["sea", func(): wl._sea_tick(0.016, true, false)], ["beach", func(): wl._beach_tick(0.016, true, false)], ["air", func(): wl._air_tick(0.016, true, false)]]:
		var us := Time.get_ticks_usec()
		for i in 200:
			part[1].call()
		print("LOOK %s: %.2f ms a frame" % [part[0], (Time.get_ticks_usec() - us) / 200000.0])
	for on in [true, false, true, false]:      # the drawing: frames with the new animals and without
		for n in w.root.get_children():
			if n.has_meta("wild"):
				n.visible = on
		wl.get_parent().set_process(on)
		await _wait(5)
		var ms := Time.get_ticks_msec()
		await _wait(40)
		print("LOOK new animals %s: %.1f ms a frame, %d draw calls" % [on, (Time.get_ticks_msec() - ms) / 40.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("LOOK draw calls in this view: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	await _settle(22.0)
	_look(wl._owl.n.position + Vector3(0, 0.2, 0), Vector3(0.5, 0.2, 1.3))
	await _shot("zoo_owl")
	w.cam_free = false
	await _wait(20)
	await _shot("zoo_night")

# ---------------------------------------------------------------- odd things, notices, journal

func _odd() -> void:
	await _settle(14.0)
	var e = game.engine
	var Eggs = load("res://scripts/games/beached2/beached2_eggs.gd")
	for a in Eggs.ANIMALS.keys().slice(0, 5):
		game._meet(a)
	await _wait(10)
	await _shot("odd_meet")
	for i in 5:
		game._meet("!gary")
	if not e.flags.odd.has("gary"):
		bad("Gary did not count after 5 taps")
	await _wait(6)
	await _shot("odd_gary")
	for i in 30:
		game._count_step("jump")
	for i in 3:
		game._count_step("jump")
		game._count_step("crouch")
	for o in ["gravity", "dance"]:
		if not e.flags.odd.has(o):
			bad(o + " did not count")
	await _wait(20)
	await _shot("odd_dance")
	for k in 4:
		e.enqueue("inspect", "")
		_play_on()
	if not e.flags.odd.has("knock"):
		bad("knock did not count")
	# every other one can be found
	for o in Eggs.ODD:
		if not Eggs.SAYS.has(o.id) and not o.id in ["calendar", "name"]:
			bad("odd %s has nothing to say" % o.id)
		if not e.flags.odd.has(o.id):
			game._odd(o.id, "x" if o.id in ["calendar", "name"] else "")
		if not e.flags.odd.has(o.id):
			bad("odd %s cannot be found" % o.id)
	e.flags.odd.erase("buoy")
	# the all-done notice: two jobs, then the list is empty
	game._bubble_queue.clear()
	e.enqueue("gather", "stones")
	e.enqueue("gather", "sticks")
	await _wait(3)
	var until: float = e.busy_until()
	if until <= e.t:
		bad("busy_until says nothing is going on")
	game.clock_offset += until + 2.0 - e.t
	await _wait(4)
	if not game._toast.visible or not str(game._toast.text).begins_with("✔"):
		bad("no all-done notice (%s, queue %d)" % [game._toast.text, e.queue.size()])
	await _shot("odd_done")
	game._open_journal()
	await _wait(6)
	await _shot("odd_journal")
	var sc = null
	for n in game._panel.find_children("*", "ScrollContainer", true, false):
		sc = n
	if sc:
		sc.scroll_vertical = 700
		await _shot("odd_journal2")
	game._close_panel()

# ---------------------------------------------------------------- her at work

func _jobs() -> void:
	await _settle(10.0)
	var e = game.engine
	var w = game.world
	var c = w.castaway
	for id in ["hammock", "frond_shelter", "crafting_stump", "campfire", "garden_plot", "fish_trap", "frond_bed"]:
		e.structures[id] = {"built": e.t, "fuel_until": e.t + 50 * 3600.0}
	e.structures.fish_trap["catch"] = ["fish_small"]
	for it in load("res://scripts/games/beached2/beached2_data.gd").items():
		e.add(it, 20)
	w.sync()
	game.after_change()
	for j in [["gather", "stones"], ["gather", "bamboo"], ["haul", "crate"], ["haul", "barrel"], ["shake", "E"], ["chop", "F"], ["fish", ""], ["spear", ""], ["craft", "spark_kit"], ["craft", "sundial"],
			["craft", "cook_fish"], ["fuel", "stick"], ["plant", ""], ["empty_trap", ""], ["tally", ""], ["inspect", ""], ["shore", ""], ["seawater", ""], ["dismantle", "frond_bed"], ["nap", ""], ["sleep", "hammock"], ["sleep", "frond_shelter"]]:
		e.queue.clear()
		e.sleep = {}
		e.bars = {"hp": 95.0, "food": 60.0, "water": 60.0, "energy": 40.0}
		if j[0] == "shore":
			e.shore.pile["shell"] = 2
		var why: String = e.enqueue(j[0], j[1])
		var tag := "%s_%s" % [j[0], j[1]]
		if why != "":
			print("LOOK job %s not now: %s" % [tag, why])
			continue
		await _wait(2)
		c.position = game._stand_spot(j[0], j[1]) if not j[0] in ["sleep", "nap"] else game._bed_spot(j[1] if j[1] != "" else "hammock")
		await _wait(5)
		w.cam_free = true
		var at: Vector3 = c.spot3() + Vector3(0, 0.8, 0)
		await _wait(14)
		at = c.spot3() + Vector3(0, 0.8, 0)
		var f: Vector2 = c.forward().rotated(0.8)
		_look(at, Vector3(f.x, 0.3, f.y) * 3.4)
		await _wait(1)
		root.get_texture().get_image().save_jpg(out_dir.path_join("job_%s.jpg" % tag), 0.9)
		print("LOOK job %-22s pose %-9s job %-11s clip %s" % [tag, c.pose, c.job, c._mix_clip])

# ---------------------------------------------------------------- the story's waits

func _lapse() -> void:
	await _settle(10.0)
	var e = game.engine
	var D = load("res://scripts/games/beached2/beached2_data.gd")
	for w in [["sleep_bed", "sleep", "frond_bed"], ["sleep_hammock", "sleep", "hammock"], ["sleep_storm", "sleep", "frond_shelter"], ["T11", "nap", ""]]:
		e.queue.clear()
		e.sleep = {}
		for b in ["frond_bed", "hammock", "frond_shelter"]:
			e.structures[b] = {"built": e.t}
		e.tut = -1
		e.quest = "T11" if w[0] == "T11" else ""
		for i in D.TUT.size():
			if str(D.TUT[i].id) == w[0]:
				e.tut = i
		game.after_change()
		var why: String = e.enqueue(w[1], w[2])
		game.world.castaway.position = game._bed_spot(w[2] if w[2] != "" else "hammock")
		var from: float = e.t
		var ms := Time.get_ticks_msec()
		await _wait(3)
		while (not e.sleep.is_empty() or not e.queue.is_empty()) and Time.get_ticks_msec() - ms < 25000:
			await process_frame
		var secs := (Time.get_ticks_msec() - ms) / 1000.0
		print("LOOK wait %-14s %4.0f island minutes in %.1f real seconds %s" % [w[0], (e.t - from) / 60.0, secs, why])
		if secs > 16.0:
			bad("%s still takes too long" % w[0])

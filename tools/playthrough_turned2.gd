extends SceneTree

## A player bot for Turned (3D, id turned2): begins a new story in the real game scene and plays to the end of what is
## built (phase 2: the locked door on the one road, the stairs at home on the other): walks round the furniture (a path search over the same bodies she bumps into), presses A, picks dialogue
## options. Prints the state at every stage and stops at the first place it cannot go on ("STUCK").
##   godot --headless --path . --script res://tools/playthrough_turned2.gd
##   ... in a window with "-- <out_dir> [level] [from] [fight|feed]" it also takes a picture at every stage.
##   from: "street", "home", "harbor", "storeroom", "road", "priest", "list", "garlic", "park", "greenhouse", or a chapter of phase 2
##   ("midnight", "church", "name" with fight; "walk_home", "noon", "visit", "lesson" with feed): starts there with the flags the story would have (skips what is before)
##   a fifth word, "feed,ending,home": only pictures whose name has one of these in it (each picture costs seconds on a slow PC)
##   a sixth word, a chapter: stops when that one is reached
##   fight: she keeps her eyes on his face to the end (the default). feed: she never pulls the view back, and stops in time on the
##   bench. feed2: the same road, and she does not stop.
## The player's real save and choices are put back at the end.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Save = preload("res://scripts/games/turned2/turned2_save.gd")
const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const DT := 1.0 / 30.0
const CELL := 0.25

var out := ""
var game: Control
var world: Node3D
var hud: Control
var stuck := false
var lines := 0
var ending := "fight"
var only := PackedStringArray()
var stop_at := ""
var _shot_n := 0
var _free := {}
var _free_area := ""
var _people: Array = []          # [Vector2] people in the way (only once she has bumped into one)
var _t0 := 0
var lost := PackedStringArray()   # mission and place where the compass had nothing to show

func _initialize() -> void:
	_run()

func _run() -> void:
	# never on a real player's folder: it is signed in, and what a bot earns would go to the live server as awards
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	_t0 = Time.get_ticks_msec()
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 and a[0] != "-" else ""
	Prefs.test_level = int(a[1]) if a.size() > 1 else 0
	var from: String = a[2] if a.size() > 2 and a[2] != "-" else ""
	ending = a[3] if a.size() > 3 else "fight"
	only = a[4].split(",") if a.size() > 4 and a[4] != "-" else PackedStringArray()
	stop_at = a[5] if a.size() > 5 else ""
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var backup := FileAccess.get_file_as_string(Save.PATH) if FileAccess.file_exists(Save.PATH) else ""
	Save.clear()
	game = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	print("scene loaded ", Time.get_ticks_msec() - _t0, " ms")
	root.add_child(game)
	print("scene up ", Time.get_ticks_msec() - _t0, " ms")
	for i in 4:
		await process_frame
	await shot("landing")
	print("landing up ", Time.get_ticks_msec() - _t0, " ms")
	game.home.play_now(game._new_game)
	print("play pressed ", Time.get_ticks_msec() - _t0, " ms")
	while game.world == null:
		await process_frame
	print("world up ", Time.get_ticks_msec() - _t0, " ms")
	world = game.world
	hud = game.hud
	world.sync_load = true
	game.set_process(false)
	world.set_process(false)
	world.rig.set_process(false)
	hud.set_process(false)
	world.kit_up = false
	await _play(from)
	game.queue_free()
	await process_frame
	Save.clear()
	if backup != "":
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	print("\nPLAYTHROUGH ", "STOPPED (stuck)" if stuck else "REACHED THE END", ", %d spoken lines, %d s" % [lines, (Time.get_ticks_msec() - _t0) / 1000])
	quit(1 if stuck else 0)

# ---------------------------------------------------------------- helpers

func note(msg: String) -> void:
	print("  ", msg)

func state(stage: String) -> void:
	var e = world.engine
	print("== %s | area=%s mode=%s | mission=%s | %s day %d | hp %d/%d blood %d | items=%s flags=%d journal=%d" % [
		stage, world.area.id, world.mode, e.mission, world.clock.hour_text(), world.clock.day, int(e.hp), int(e.max_hp), int(e.blood), str(e.items), e.flags.size(), e.journal.size()])

func fail(msg: String) -> void:
	stuck = true
	print("!! STUCK: ", msg, "  [she is at ", world.player.position, ", can do ", world._cand.get("id", "-"), ", follower ", world._fol_state, ", says '", hud.caption_text(), "']")
	state("where it stopped")
	await shot("stuck")

func step(seconds: float) -> void:
	for i in maxi(1, int(seconds / DT)):
		world._process(DT)
		hud._process(DT)

## A real frame, so bodies of a new place are known to the physics and pictures are drawn.
func settle() -> void:
	await physics_frame
	await physics_frame

func _wanted(name: String) -> bool:
	if out == "" or DisplayServer.get_name() == "headless":
		return false
	for w in only:
		if w in name:
			return true
	return only.is_empty()

func shot(name: String) -> void:
	if not _wanted(name):
		return
	for i in 5:
		if world != null:
			step(DT)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join("%02d_%s.jpg" % [_shot_n, name]), 0.88)
	_shot_n += 1

func until(cond: Callable, limit_s: float = 10.0) -> bool:
	var t := 0.0
	while t < limit_s:
		if cond.call():
			return true
		step(0.1)
		t += 0.1
		if int(t * 10.0) % 10 == 0:
			await settle()
	return cond.call()

func in_play(area_id: String = "") -> bool:
	return world.mode == "play" and (area_id == "" or world.area.id == area_id)

## A cell is x, z and the floor (0, or -1 for the ground floor of her house).
func _cell(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / CELL), roundi(p.z / CELL), -1 if world.area.below(p) else 0)

func _at(c: Vector3i) -> Vector3:
	var p := Vector3(c.x * CELL, world.area.low if c.z < 0 else 0.0, c.y * CELL)
	p.y = world.area.ground(p)
	return p

func _is_free(c: Vector3i) -> bool:
	if _free_area != world.area.id:
		_free_area = world.area.id
		_free = {}
	if not _free.has(c):
		var p := _at(c)
		_free[c] = world.area.bounds.has_point(p + Vector3(0, 0.5, 0)) and world.area.is_free(p, 0.29)
	return _free[c]

func path_to(p: Vector3, near: float) -> PackedVector3Array:
	var s: Vector3 = world.player.position
	var a := _cell(s)
	var floor_ := -1 if world.area.below(p) else 0
	var goal := Vector2(p.x, p.z)
	var open := {a: 0.0}
	var came := {a: a}
	var cost := {a: 0.0}
	var end := a
	var found := false
	var n := 0
	while not open.is_empty() and n < 40000:
		n += 1
		var c: Vector3i = a
		var best := INF
		for k in open:
			if open[k] < best:
				best = open[k]
				c = k
		open.erase(c)
		if c.z == floor_ and (Vector2(c.x, c.y) * CELL).distance_to(goal) <= near:
			end = c
			found = true
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var next := _at(c) + Vector3(d.x, 0, d.y) * CELL
			next.y = world.area.ground(next)
			if absf(next.y - _at(c).y) > 0.6:
				continue
			var q := _cell(next)
			var g: float = cost[c] + Vector2(d).length() * CELL
			if g >= cost.get(q, INF) or not _is_free(q):
				continue
			var busy := false
			for v in _people:
				if (Vector2(q.x, q.y) * CELL).distance_to(v) < 0.75:
					busy = true
			if busy:
				continue
			if d.x != 0 and d.y != 0 and not (_is_free(c + Vector3i(d.x, 0, 0)) and _is_free(c + Vector3i(0, d.y, 0))):
				continue
			cost[q] = g
			came[q] = c
			open[q] = g + (Vector2(q.x, q.y) * CELL).distance_to(goal) * 1.05
	var r := PackedVector3Array()
	if not found:
		return r
	while end != a:
		r.append(Vector3(end.x * CELL, 0, end.y * CELL))
		end = came[end]
	r.reverse()
	return r

## Walks there like a player: the stick pushed towards the next point of the way, seen from the camera.
func walk(p: Vector3, near: float = 0.35, run: float = 0.0, limit_s: float = 90.0) -> bool:
	await settle()
	if world.goal_points().is_empty() and world.engine.mission != "":      # the compass must always know where the story goes on
		var k := "%s in %s" % [world.engine.mission, world.area.id]
		if not k in lost:
			lost.append(k)
			note("NO GOAL on the compass: " + k)
	var way := path_to(p, near)
	if way.is_empty():
		if Vector2(world.player.position.x - p.x, world.player.position.z - p.z).length() <= near + 0.3:
			return true
		note("no way to %s from %s" % [str(p), str(world.player.position)])
		var near_free := 0
		for q in _free:
			near_free += 1 if _free[q] else 0
		note("  %d cells looked at, %d free; free here: %s" % [_free.size(), near_free, str(world.area.is_free(world.player.position, 0.29))])
		return false
	var i := 0
	var t := 0.0
	var mark: Vector3 = world.player.position
	var still := 0.0
	world.test_run = run
	while i < way.size() and t < limit_s:
		if world.mode != "play":
			world.test_dir = Vector2.ZERO
			return false
		var d: Vector3 = way[i] - world.player.position
		d.y = 0.0
		if d.length() < (0.18 if i == way.size() - 1 else 0.3):
			i += 1
			continue
		d = d.normalized()
		var f := Vector3(sin(world.rig.yaw), 0, cos(world.rig.yaw))
		var r := f.cross(Vector3.UP)
		world.test_dir = Vector2(d.dot(r), -d.dot(f))
		step(DT)
		t += DT
		if int(t / DT) % 20 == 0:
			await settle()
			if world.player.position.distance_to(mark) < 0.12:
				still += DT * 20.0
				if still > 1.0:                      # somebody is standing there: round them
					still = 0.0
					_people = []
					for n in world._npcs + ([world._follower] if world._follower != null else []):
						if n != null and n.visible:
							_people.append(Vector2(n.position.x, n.position.z))
					way = path_to(p, near)
					_people = []
					i = 0
			else:
				still = 0.0
			mark = world.player.position
	world.test_dir = Vector2.ZERO
	step(0.1)
	return i >= way.size()

## Goes to a thing until A would do it, and does it.
## Through one of the two long ways (turned2_tunnels.gd LINKS) on foot, by way of these points: in the middle the other place
## takes this one's stead, with nothing black in between.
func through(link: String, by: Array = []) -> bool:
	const Tunnels = preload("res://scripts/games/turned2/turned2_tunnels.gd")
	var here: String = world.area.id
	for l in Tunnels.links(here):
		if l[0].name != link:
			continue
		var w: Dictionary = l[0]
		var first: bool = here == w.a
		var off := Tunnels.link_shift(w, here)
		var on := Tunnels.link_shift(w, l[1])
		var gate := Tunnels.world_of(w, w.x0 if first else w.x1, w.z0 - 1.2 if first else w.z1 + 1.2) + off
		var bend := Tunnels.world_of(w, w.x0 if first else w.x1, w.zm) + off
		for p in by + [gate, bend]:
			for tries in 6:
				if await walk(p, 0.5):
					break
				if world.mode == "dialogue":
					await read()
				await until(func(): return in_play(), 4.0)
			if world.area.id != here or Vector2(world.player.position.x - p.x, world.player.position.z - p.z).length() > 0.9:
				await fail("could not walk to %s on the way through '%s'" % [str(p), link])
				return false
		await shot("way_%s_%s" % [link, here])
		if not await until(func(): return world._keep.has(l[1]), 900.0):
			note("the other end of '%s' was not ready" % link)
		var last := Tunnels.world_of(w, w.x1 if first else w.x0, w.zm)
		var t := 0.0
		var black := false
		while world.area.id == here and t < 12.0:
			var d: Vector3 = (last + off - world.player.position).normalized()
			var f := Vector3(sin(world.rig.yaw), 0, cos(world.rig.yaw))
			world.test_dir = Vector2(d.dot(f.cross(Vector3.UP)), -d.dot(f))
			step(DT)
			t += DT
			black = black or hud.fade > 0.05
			if int(t / DT) % 20 == 0:
				await settle()
		world.test_dir = Vector2.ZERO
		if black:
			await fail("a black screen on the way through '%s'" % link)
			return false
		if not await until(func(): return in_play(l[1]), 4.0):
			await fail("'%s' does not lead to %s" % [link, l[1]])
			return false
		await settle()
		await shot("way_%s_%s" % [link, l[1]])
		if not await walk(last + on, 0.6) or not await walk(Tunnels.world_of(w, w.x1 if first else w.x0, w.z1 + 1.2 if first else w.z0 - 1.2) + on, 0.6):
			await fail("could not leave the way '%s' in %s" % [link, l[1]])
			return false
		state("through '%s', in %s" % [link, l[1]])
		return true
	await fail("there is no way '%s' in %s" % [link, here])
	return false

func use(iid: String, press := true, run: float = 0.0) -> bool:
	var it: Dictionary = world.area.interact(iid)
	if it.is_empty():
		fail("there is no '%s' in %s" % [iid, world.area.id])
		return false
	if not await walk(it.pos, float(it.r) * 0.45, run):
		if world.mode == "play":
			await fail("could not walk to " + iid)
		return false
	world.player.face(it.mark)
	step(0.15)
	if str(world._cand.get("id", "")) != iid:
		await fail("at '%s' A would do '%s'" % [iid, world._cand.get("id", "")])
		return false
	if press:
		world.press_a()
		step(0.15)
	return true

func talk(id: String) -> bool:
	for n in world._npcs:
		if n.id == id:
			if not await walk(n.position, 1.1):
				await fail("could not walk to " + id)
				return false
			world.player.face(n.position)
			step(0.1)
			world.press_a()
			step(0.1)
			return true
	await fail("nobody called " + id)
	return false

func read(picks: Array = [], pictures: Array = [], one: String = "") -> void:
	var guard := 0
	var pick_i := 0
	var line := 0
	while world.mode == "dialogue" and guard < 90 and (one == "" or world.dlg.scene_id == one):
		guard += 1
		if world._card_open():
			step(0.8)
			await shot("card_%s_%d" % [world.dlg.scene_id, line])
			world.press_a()
			step(0.3)
			continue
		var v: Dictionary = world.dlg.view()
		if v.is_empty():
			break
		if line in pictures:
			step(0.6)
			hud.dialogue_skip()
			if _wanted("talk_%s_%d" % [world.dlg.scene_id, line]):
				for i in 12:                                    # real frames: a hand needs its half second
					await process_frame
			await shot("talk_%s_%d" % [world.dlg.scene_id, line])
		line += 1
		if str(v.get("kind", "")) == "choice":
			var opts: Array = v.get("options", [])
			if pick_i >= picks.size():
				return
			var want: String = str(Text.DIALOGUE.get(picks[pick_i], picks[pick_i]))
			var idx := opts.find(want)
			if idx < 0:
				await fail("the option '%s' is not offered in %s" % [picks[pick_i], str(opts)])
				return
			world.dlg.selected = idx
			pick_i += 1
		lines += 1
		hud.dialogue_skip()
		world.press_a()
		step(0.1)
	step(0.1)

# ---------------------------------------------------------------- the story

func _play(from: String) -> void:
	state("new story")
	if from != "":
		if not await _jump(from):
			return
	else:
		if not await _morning():
			return
	if from in AFTER:
		await _after(from)
		return
	if from in ["", "street"] and not await _town():
		return
	if from in ["", "street", "home"] and not await _home():
		return
	if from in ["", "street", "home", "harbor", "storeroom"] and not await _harbor():
		return
	if from in ["", "street", "home", "harbor", "storeroom", "road"] and not await _road():
		return
	if from in ["", "street", "home", "harbor", "storeroom", "road", "priest"] and not await _priest():
		return
	if stop_at == "list" or not from in ["garlic", "park", "greenhouse"] and not await _list():
		return
	if stop_at == "garlic" or not from in ["park", "greenhouse"] and not await _garlic():
		return
	if stop_at == "park" or from != "greenhouse" and not await _park():
		return
	if stop_at == "greenhouse":
		return
	if from in AFTER:
		await _after(from)
		return
	await _greenhouse()
	if not stuck and stop_at != "after":
		await _after("midnight" if ending == "fight" else "walk_home")

const FIGHT := ["midnight", "church", "name", "monday", "dawn", "tuesday", "roam"]
const EMBRACE := ["walk_home", "noon", "visit", "lesson", "fourth", "trail", "accept", "roam_fed"]
const AFTER := FIGHT + EMBRACE

func _jump(from: String) -> bool:
	world.jump_to(from)
	if not await until(func(): return in_play(world.CHAPTERS[from][0]) or world.mode == "dialogue", 8.0):
		await fail("could not jump to " + from)
		return false
	state("jumped to " + from)
	return true

func _morning() -> bool:
	step(T.f("prologue.black_s") + T.f("prologue.fade_in_s") * 0.6)
	await shot("waking")
	step(T.f("prologue.fade_in_s") * 0.4 + T.f("prologue.thirsty_s") + 0.5)
	world.press_a()
	step(1.5)
	await shot("sitting")
	step(T.f("prologue.sit_s") + T.f("prologue.sit_gap_s"))
	world.press_a()
	step(T.f("prologue.wipe_s") + T.f("prologue.felt_s") + T.f("prologue.unlock_gap_s") + 1.0)
	if not world.engine.dpad:
		await fail("the walk did not unlock (prologue at %s)" % world._pro)
		return false
	state("free in the bedroom")
	await shot("bedroom")
	if not await use("mirror"):
		return false
	step(1.8)
	await shot("mirror")
	step(3.4)
	await shot("mirror_close")
	world.press_a()
	step(0.8)
	await until(func(): return world.engine.has_flag("thought"), 14.0)
	state("after the mirror")
	if not world.engine.has_flag("thought"):
		await fail("the thoughts after the mirror never came")
		return false
	if not await walk(Vector3(10.9, 0, 2.7)):
		return false
	step(0.2)
	world.press_a()
	step(3.0)
	if not world.engine.has_flag("pockets"):
		await fail("no pockets")
		return false
	if not await use("towel"):
		return false
	step(3.0)
	if not await use("calendar"):
		return false
	step(3.0)
	if not await use("coat"):
		return false
	await read(["coat_opt_wear", "coat_opt_right", "coat_opt_done"], [0, 4])
	state("the coat is done")
	if not world.engine.has_item("note"):
		await fail("no note after the coat")
		return false
	if world._card_open():
		await shot("card")
		world.press_a()
		step(0.2)
	if not await walk(Vector3(8.2, world.area.low, 3.4)):        # down the stairs, no button and no fade
		await fail("could not walk down the stairs")
		return false
	await shot("hall")
	if not await use("front_door"):
		return false
	if not await until(func(): return in_play("street"), 8.0):
		await fail("the front door led nowhere")
		return false
	state("in the street")
	return true

func _town() -> bool:
	step(0.5)
	await shot("street")
	if not await use("bar_door", false, 1.0):
		return false
	await shot("pub_door")
	state("at the pub door")
	world.press_a()
	if not await until(func(): return world.mode == "dialogue", 8.0):
		await fail("nobody spoke in the pub")
		return false
	await read([], [0, 2, 4])
	if not await until(func(): return in_play("street"), 10.0):
		await fail("not thrown out")
		return false
	state("thrown out")
	await until(func(): return world._follower != null, 8.0)
	step(2.0)
	if world._follower == null:
		await fail("nobody followed")
		return false
	if not await walk(Vector3(44, 0, -2.6)):
		await fail("could not walk west")
		return false
	step(1.0)
	await shot("followed")
	if not await walk(Vector3(31.9, 0, -6.4)) or not await walk(Vector3(31.6, 0, -12.5)):
		await fail("could not go into the lane")
		return false
	await until(func(): return world._fol_state == "mouth", 25.0)
	step(4.0)
	await walk(world._follower.position, 2.6)
	if not await until(func(): return str(world._cand.get("id", "")) == "grab_follower", 2.0):
		await fail("he did not come to the corner")
		return false
	await shot("lane")
	world.press_a()
	step(0.4)
	await read([], [0, 3])
	if not await until(func(): return in_play("street"), 6.0):
		await fail("the talk in the lane never ended")
		return false
	await shot("companion")
	if not await use("house_door"):
		return false
	if not await until(func(): return in_play("house"), 10.0):
		await fail("not home with the witness")
		return false
	state("home with the witness")
	return true

func _home() -> bool:
	await shot("home_witness")
	if not await use("coat"):
		return false
	await read([], [0, 2])
	if world._card_open():
		world.press_a()
		step(0.2)
	if not world.engine.has_item("watch"):
		await fail("no watch")
		return false
	if not await use("matches"):
		return false
	step(2.5)
	if not await use("scarf"):
		return false
	step(1.0)
	if not await talk("witness"):
		return false
	if world.mode != "dialogue":
		await fail("the witness said nothing")
		return false
	await read([], [0, 3])
	if not await until(func(): return in_play("street"), 10.0):
		await fail("not out on the street with him")
		return false
	state("out with him, to the cigar shop")
	if world._fol_state != "companion":
		await fail("he does not come along")
		return false
	return await through("quay", [Vector3(40, 0, 0), Vector3(80, 0, 0), Vector3(118, 0, -9.3)])

func _harbor() -> bool:
	step(1.0)
	await shot("harbor")
	if not await use("cigar_door", false, 1.0):
		return false
	await shot("cigar_door")
	world.press_a()
	if not await until(func(): return world.mode == "dialogue", 8.0):
		await fail("nobody spoke in the shop")
		return false
	await read([], [0, 3])
	if not await until(func(): return world.mode == "dialogue", 14.0):
		await fail("no storeroom")
		return false
	state("the storeroom")
	await shot("storeroom")
	await read([], [1])
	await until(func(): return in_play(), 4.0)
	state("after the storeroom")
	if not await talk("shopkeeper"):
		return false
	if world.mode != "dialogue":
		await fail("the shopkeeper said nothing")
		return false
	await read([], [0, 3])
	if not await until(func(): return in_play("harbor"), 12.0):
		await fail("not out of the shop with him")
		return false
	state("out of the shop with the shopkeeper")
	return await through("woods")

func _road() -> bool:
	step(1.0)
	await shot("road")
	var road: PackedVector3Array = world.area.paths["road"]
	var stops := [20.0, 38.0, 55.0, 75.0, 91.0, 105.0, 118.0, 135.0, 150.0]
	for x in stops:
		var p: Vector3 = road[0]
		for q in road:
			if absf(q.x - x) < absf(p.x - x):
				p = q
		for tries in 6:
			if await walk(p, 0.8):
				break
			if world.mode == "dialogue":
				state("on the road, x %d" % int(x))
				await read(["br_opt_see"], [0, 2])
				await until(func(): return in_play(), 6.0)
			else:
				await until(func(): return in_play(), 4.0)
		await shot("road_%d" % int(x))
	state("at the end of the road")
	if not await use("priest_door"):
		return false
	await read([], [0, 1, 2, 3, 6])
	if not await until(func(): return world.area.id == "priest_house" and world.mode == "dialogue", 12.0):
		await fail("the old man did not let them in")
		return false
	state("with the old man")
	return true

func _priest() -> bool:
	if world.mode != "dialogue":
		await until(func(): return world.mode == "dialogue", 6.0)
	await read(["s7_19"], [0, 2, 3, 5, 6, 8, 11, 12, 13, 15, 16, 17])
	if not await until(func(): return in_play("priest_house"), 6.0) or not world.engine.has_flag("met_old_man"):
		await fail("the talk with the old man did not end")
		return false
	step(4.5)
	state("free in the old man's room")
	await shot("priest_free")
	for iid in ["ph_books", "ph_herbs", "ph_notes", "ph_wall", "ph_window", "ph_door"]:
		if not await use(iid):
			return false
		step(0.4)
		if hud.caption_text() == "":
			await fail("nothing is said at " + iid)
			return false
		if iid == "ph_wall":
			await shot("ph_wall")
		step(3.4)
	if not await talk("oldman"):
		return false
	if world.mode != "dialogue":
		await fail("the old man said nothing")
		return false
	await read(["s7_25", "s7_30", "s7_34", "s7_39", "s7_43", "s7_50"], [0, 2, 9, 15, 24, 26])
	if world.mode == "dialogue" and not world.engine.has_flag("slept_there"):
		await fail("she did not go to bed: %s" % str(world.dlg.view()))
		return false
	if not await until(func(): return world.engine.has_flag("slept_there") and world.mode == "dialogue" and world.dlg.scene_id == "old_man_dusk", 14.0):
		await fail("no dusk")
		return false
	state("dusk")
	await read([], [0, 1, 3])
	if not await until(func(): return in_play("night_road"), 12.0):
		await fail("not out of the old man's door")
		return false
	state("before the old man's house")
	step(1.0)
	await shot("woods_dusk")
	var road: PackedVector3Array = world.area.paths["road"]
	var back: Array = []
	for x in [135.0, 118.0, 105.0, 91.0, 75.0, 55.0, 38.0, 20.0, 2.0]:
		var p: Vector3 = road[0]
		for q in road:
			if absf(q.x - x) < absf(p.x - x):
				p = q
		back.append(p)
	return await through("woods", back)

func _list() -> bool:
	if world.area.id == "harbor":
		step(1.0)
		await shot("harbor_dusk")
		if not await use("cigar_door"):
			return false
	if not await until(func(): return world.area.id == "cigar_shop" and world.mode == "dialogue", 10.0):
		await fail("the shopkeeper did not speak")
		return false
	await read([], [0, 1, 2, 4, 9, 10])
	step(0.8)
	if world._card_open():
		await shot("card_list")
		world.press_a()
		step(0.4)
	await read([], [0, 4, 5, 9])
	if not world.engine.has_item("list") or not world.engine.has_item("watch_cloth") or world.engine.mission != "home_list":
		await fail("no list, watch or mission after the shop")
		return false
	state("the list")
	if not await talk("shopkeeper"):
		return false
	step(3.5)
	if not await use("cigar_exit"):
		return false
	if not await until(func(): return in_play("harbor"), 10.0):
		await fail("not out on the quay")
		return false
	if not await through("quay", [Vector3(60, 0, 0), Vector3(30, 0, 0), Vector3(6, 0, -1)]):
		return false
	for p in [Vector3(112, 0, -8.0), Vector3(80, 0, 0), Vector3(40, 0, 0)]:
		if not await walk(p, 0.6):
			await fail("could not walk home")
			return false
	step(1.0)
	await shot("street_late")
	if not await use("house_door"):
		return false
	return true

func _garlic() -> bool:
	if not await until(func(): return world.area.id == "house" and world.mode == "dialogue", 10.0):
		await fail("he is not waiting at home")
		return false
	state("he waits on the stairs")
	await read(["s9_7" if ending == "fight" else "s9_11"], [0, 1, 3, 4, 6, 9, 10, 11])
	if not await until(func(): return in_play("house"), 4.0) or not world.engine.has_item("garlic"):
		await fail("he gave her no garlic")
		return false
	state("the garlic is in her bag")
	world.press_a()                                    # (nothing happens by itself: she has to take it out of the bag)
	step(0.5)
	world.use_item("garlic")
	step(0.3)
	if world.mode != "dialogue":
		await fail("she does not eat it")
		return false
	await read([], [0, 1, 2, 3])
	step(0.8)
	if world._card_open():
		await shot("card_list_crossed")
		world.press_a()
		step(0.4)
	await read([], [0, 1, 2, 4, 6])
	if not "garlic" in world.engine.ingredients or world.engine.with_her != "witness":
		await fail("no garlic, or he does not come along")
		return false
	state("the garlic")
	await shot("home_after")
	if not await use("front_door"):
		return false
	return true

func _park() -> bool:
	if not await until(func(): return in_play("street"), 10.0):
		await fail("not in the street")
		return false
	step(1.5)
	await shot("street_with_him")
	if not await use("park_gate"):
		return false
	await read([], [0, 1])
	if not await use("park_rail"):
		return false
	await read([], [0, 1, 3])
	if not await until(func(): return in_play("street") and world.player.position.z > 6.2, 10.0):
		await fail("not through the fence")
		return false
	state("in the park")
	step(1.0)
	await shot("park")
	for p in [Vector3(36.4, 0, 12.6), Vector3(41.2, 0, 16.2)]:
		if not await walk(p, 0.5):
			await fail("could not walk to %s in the park" % str(p))
			return false
		step(0.4)
		await shot("park_%d" % int(p.x))
		step(5.0)
	if not world.engine.has_flag("park_bench") or not world.engine.has_flag("park_drops"):
		await fail("the bench or the drops said nothing")
		return false
	if not await use("greenhouse_door"):
		return false
	await read([], [0, 1, 3])
	return true

func _greenhouse() -> void:
	if not await until(func(): return in_play("greenhouse"), 12.0):
		await fail("not in the greenhouse")
		return
	state("in the greenhouse")
	step(1.0)
	await shot("greenhouse")
	for z in [6.0, 8.2, 9.9]:
		if world.mode == "play" and not await walk(Vector3(3.5, 0, z), 0.5) and world.mode == "play":
			await fail("could not walk to z %.1f in the greenhouse" % z)
			return
		step(0.5)
		await shot("greenhouse_%d" % int(z))
		if world.mode == "play":
			await until(func(): return world.mode != "play", 5.5)
	if world.mode != "dialogue":
		await fail("he did not speak")
		return
	await read([], [0, 1, 2, 3])
	if world.mode != "gaze":
		await fail("she does not listen (mode %s)" % world.mode)
		return
	state("listening")
	var g = world.act2.gaze
	var t := 0.0
	var next := 1.0
	var said := {}
	while world.mode == "gaze" and t < 150.0:
		if ending == "fight":                                     # an ordinary player: pulls it back when it has slipped
			var want: Vector2 = g._angles(world.act2.mouth_at()) - g.v
			if want.length() > 0.10:
				g.turn(want.limit_length(1.1 * DT))
			if g.asking and world.hud.a_label == "aloe":
				await shot("gaze_aloe")
				world.press_a()
		step(DT)
		t += DT
		if hud.caption_text() != "" and not said.has(hud.caption_text()):
			said[hud.caption_text()] = true
			note("%5.1f s  desire %.2f  %s" % [t, g.desire, hud.caption_text()])
		if t > next and next < 60.0:
			next = t + (9.0 if ending == "fight" else 2.0)
			await shot("gaze_%d" % int(t))
	state("after %.1f s of listening, desire %.2f" % [t, g.desire])
	if world.engine.path != {"fight": "fight", "feed": "embrace", "feed2": "embrace"}[ending]:
		await fail("the path is '%s'" % world.engine.path)
		return
	await read([], [0, 1, 2, 3, 5, 6, 8, 9, 10, 12])
	if not await until(func(): return in_play(), 14.0):
		await fail("the greenhouse never gave her back")
		return
	state("the way back")
	if not await use("greenhouse_exit") or not await until(func(): return in_play("street"), 10.0):
		await fail("could not leave the greenhouse")
		return
	step(1.0)
	await shot("park_after")
	if not await use("park_rail_in") or not await until(func(): return world.area.id == "street" and world.mode in ["play", "dialogue"] and world.player.position.z < 5.8, 10.0):
		await fail("could not leave the park")
		return
	state("back on her street")

# ---------------------------------------------------------------- phase 2 (docs/turned2/PHASE2_SCRIPT.md)

## Waits for a scene that begins by itself, and hears it out.
func _scene(id: String, picks: Array = [], pictures: Array = [], limit_s: float = 14.0) -> bool:
	if not await until(func(): return world.mode == "dialogue" and world.dlg.scene_id == id, limit_s):
		await fail("'%s' did not begin (%s, scene %s)" % [id, world.mode, world.dlg.scene_id])
		return false
	await read(picks, pictures, id)
	step(0.2)
	if world._card_open():
		await shot("card_" + id)
		world.press_a()
		step(0.3)
		await read([], pictures, id)
	if world.mode == "dialogue" and world.dlg.scene_id == id:
		await fail("'%s' did not end: %s" % [id, str(world.dlg.view())])
		return false
	state(id)
	return true

func _there(place: String, limit_s: float = 14.0) -> bool:
	if await until(func(): return world.area.id == place and world.mode in ["play", "dialogue"], limit_s):
		return true
	await fail("not in " + place)
	return false

func _after(from: String) -> void:
	var to: Array = FIGHT if ending == "fight" else EMBRACE
	for c in to.slice(maxi(0, to.find(from))):
		if stop_at == c:
			return
		if not await call("_" + c):
			if not stuck:
				await fail("'%s' broke off" % c)
			return
	step(3.0)
	state("the end of what is built")
	note("at home: '%s'" % hud.caption_text())
	await shot("home_end")
	for iid in ["mirror", "front_door"]:                      # nobody sits in her way on the stairs
		if not await walk(world.area.interact(iid).pos, 0.4):
			await fail("cannot get about her house any more: " + iid)
			return
	note("up the stairs and down again")
	if not world.engine.has_flag("part3_over"):
		await fail("the story is not over")

func _midnight() -> bool:
	if not world.engine.has_flag("light_seen") or world.mode == "dialogue":      # (the chapter "midnight" begins at the shop's door)
		if world.mode == "play":
			await walk(world.area.interact("house_door").pos, 0.6)
		if not await _scene("street_light", [], [0, 2]):
			return false
	if not await use("apothecary_door") or not await _there("apothecary"):
		return false
	if not await _scene("healer", ["s13A_11"], [0, 4, 12, 18, 22, 26]):
		return false
	if world.engine.ingredients.size() < 5:
		await fail("not five things crossed out: %s" % str(world.engine.ingredients))
		return false
	return await _there("house")

func _church() -> bool:
	if world.area.id == "house":                              # (the chapter "church" begins on her street)
		if not await until(func(): return in_play("house"), 10.0) or not await use("front_door") or not await _there("street"):
			return false
	if not await use("church_door"):
		return false
	if not await _scene("church_door", [], [0]) or not await _there("church") or not await _scene("clerk", [], [0, 3]):
		return false
	if not await use("family_tree") or not await _scene("family_tree", [], [0, 4, 9]) or not await _scene("clerk_again", [], [0]):
		return false
	return await _there("street")

func _name() -> bool:
	if not await until(func(): return in_play("street"), 10.0) or not await use("old_stone") or not await _scene("old_stone", [], [0, 3]):
		return false
	if not await use("house_door") or not await _there("house"):
		return false
	if not await use("portrait") or not await _scene("portrait_back", [], [1, 3]) or not await _scene("lilith", [], [0, 3, 6]):
		return false
	if not await use("front_door") or not await _scene("lock_door", [], [0]):
		return false
	return true

func _walk_home() -> bool:
	if world.area.id == "street" and world.player.position.z > 6.0:      # (the chapter begins in the park)
		if not await use("park_rail_in") or not await until(func(): return world.area.id == "street" and world.mode in ["play", "dialogue"] and world.player.position.z < 5.8, 10.0):
			await fail("could not leave the park")
			return false
	step(3.0)
	for tries in 3:                                          # the woman with the parasol speaks on the way
		if world.mode == "play" and world.engine.has_flag("parasol_met"):
			break
		if world.mode == "play":
			await walk(world.area.interact("house_door").pos, 0.6)
		if world.mode == "dialogue":
			if not await _scene("parasol_lamp", [], [0, 3]):
				return false
			await until(func(): return in_play(), 6.0)
	if not world.engine.has_flag("parasol_met"):
		await fail("she did not meet the woman with the parasol")
		return false
	if not await use("house_door") or not await _there("house"):
		return false
	if not await _scene("home_talk", ["s13B_9"], [0, 4, 9]):
		return false
	return await _there("house")

func _noon() -> bool:
	if not await _scene("noon", [], [0, 3]):
		return false
	if not await until(func(): return in_play("house"), 8.0) or not await use("front_door") or not await _there("street"):
		return false
	var t := 0.0
	for x in [60.0, 84.0, 60.0, 84.0, 60.0]:                  # up and down in the sun, until it is enough
		if world.engine.mission != "noon":
			break
		await walk(Vector3(x, 0, 2.0), 0.8)
	while world.engine.mission == "noon" and t < 60.0:
		step(0.5)
		t += 0.5
	if world.engine.mission != "shade_home":
		await fail("the sun never sent her home (blood %d)" % int(world.engine.blood))
		return false
	state("the sun")
	await shot("sun")
	if not await use("house_door") or not await _there("house"):
		return false
	return true

func _visit() -> bool:
	if not await until(func(): return in_play("house"), 10.0):
		return false
	step(3.0)
	if not await use("front_door"):
		return false
	if not await _scene("visit", ["s15B_10", "s15B_16", "s15B_20", "s15B_25", "s15B_29"], [0, 2, 5, 9, 16, 24, 29]):
		return false
	return await _there("street")

func _lesson() -> bool:
	if not await _scene("lesson", [], [0, 2]):
		return false
	world.engine.sneaking = true
	var t := 0.0
	while world.mode == "play" and t < 60.0:                  # waits for the lamplighter's back, then up to the bench
		var s = world.act2.who("sleeper")
		if world.player.position.distance_to(world.area.spots["feed"][0]) > 0.5:
			await walk(world.area.spots["feed"][0], 0.3)
		world.player.face(s.position)
		step(0.2)
		t += 0.2
		if str(world._cand.get("id", "")) == "npc:sleeper" and not world.act2.watched():
			world.press_a()
			step(0.1)
	if world.mode == "dialogue":
		await fail("she was seen, or somebody spoke: " + world.dlg.scene_id)
		return false
	if world.mode != "feed":
		await fail("she could not feed (mode %s, A does '%s')" % [world.mode, world._cand.get("id", "")])
		return false
	state("feeding")
	t = 0.0
	while world.mode == "feed" and t < 30.0:
		if ending == "feed" and t > 5.0:
			world.act2.feed.turn(Vector2(0.9, 0.5) * DT)
		step(DT)
		t += DT
		if absf(t - 3.0) < DT * 0.5 or absf(t - 9.0) < DT * 0.5:
			await shot("feed_%d" % int(t))
	note("%.1f s of feeding, then %s" % [t, world.dlg.scene_id])
	if not await _scene("fed_lives" if ending == "feed" else "fed_dies", [], [0, 1, 3]) or not await _there("house"):
		return false
	return await _scene("lesson_home", [], [0, 4])

# ---------------------------------------------------------------- phase 3 (docs/turned2/PHASE3_SCRIPT.md) and the city

## After a "To be continued" she is given back somewhere, in play.
func _given_back(place: String) -> bool:
	step(6.0)
	await shot("to_be_continued")
	for i in 6:
		if await until(func(): return in_play(place), 3.0):
			return true
		if world.mode == "ending":
			world.press_a()
	await fail("the ending never gave her back (%s in %s)" % [world.mode, world.area.id])
	return false

func _knock() -> bool:
	if not await until(func(): return in_play("house") and world.engine.mission == "knock3", 30.0):
		await fail("nobody knocks (mission '%s')" % world.engine.mission)
		return false
	step(3.5)
	await shot("knock")
	return await use("front_door")

func _monday() -> bool:
	if not await _knock() or not await _scene("p3_silver", ["s17A_10"], [1, 5, 9]):
		return false
	if not await until(func(): return in_play("house"), 8.0) or not await use("table") or not await _scene("p3_dose", [], [0, 3]):
		return false
	if world.engine.sun_dps() > 0.0:
		await fail("the dose does nothing")
		return false
	if not await until(func(): return in_play("house"), 8.0) or not await use("front_door") or not await _there("street"):
		return false
	await until(func(): return in_play("street"), 8.0)
	state("to the market, on foot")
	if not await _meet("flowers") or not await _scene("p3_flower", [], [0, 1]):
		return false
	return true

## The market's people only come when she comes: first to where they stand, then to them.
func _meet(id: String) -> bool:
	if not await walk(world.area.spots[id][0], 2.2):
		await fail("cannot walk to where %s stands" % id)
		return false
	step(1.5)
	return await talk(id)

func _dawn() -> bool:
	if not await until(func(): return in_play("street"), 10.0) or not await use("canal_steps"):
		return false
	if not await _scene("p3_wait", ["s18A_7"], [0]) or not await _scene("p3_dawn", [], [0, 1, 3], 20.0):
		return false
	await until(func(): return in_play("street"), 8.0)
	if not await use("house_door") or not await _there("house"):
		return false
	if not await until(func(): return in_play("house") and world.engine.mission == "clock_nine", 16.0):
		await fail("no Tuesday evening (mission '%s')" % world.engine.mission)
		return false
	return true

## To the clock tower: somebody waits there and speaks first.
func _to_the_clock(scene: String, pick: String, pictures: Array) -> bool:
	var at: Vector3 = world.area.spots["under_clock"][0]
	for tries in 4:
		if world.mode == "dialogue":
			break
		await walk(at, 2.6)
		step(0.5)
	return await _scene(scene, [pick], pictures)

func _tuesday() -> bool:
	if world.area.id == "house" and (not await use("front_door") or not await _there("street")):
		return false
	await until(func(): return in_play("street"), 8.0)
	return await _to_the_clock("p3_clock", "s19A_10", [0, 3]) and await _given_back("street")

func _fourth() -> bool:
	return await _knock() and await _scene("p3_parasol", [], [1, 5])

func _trail() -> bool:
	if not await until(func(): return in_play("house"), 8.0) or not await use("front_door") or not await _there("street"):
		return false
	await until(func(): return in_play("street"), 8.0)
	for i in 3:
		if not await walk(world.act2.TRAIL[i], 1.0):
			await fail("cannot walk to drop %d" % i)
			return false
		step(4.0)
		if not world.engine.has_flag("blood3_%d" % i):
			await fail("drop %d says nothing" % i)
			return false
	for tries in 4:
		if world.mode == "dialogue":
			break
		await walk(world.area.spots["by_rail"][0], 1.9)
		step(0.5)
	return await _scene("p3_hurt", ["s18B_7"], [0, 4, 8])

func _accept() -> bool:
	await until(func(): return in_play("street"), 8.0)
	return await _to_the_clock("p3_accept", "s19B_14", [0, 6, 13]) and await _given_back("street")

## The story is told as far as it goes: she does an errand, finds a thing and goes home to bed.
func _roam() -> bool:
	if world.area.id != "street":
		if not await use("front_door") or not await _there("street"):
			return false
	await until(func(): return in_play("street"), 8.0)
	step(1.0)
	if world.act2.city.dark():
		await shot("market_night")
	if not await use("notice_board") or not await _scene("q_letters", [], [0]):
		return false
	for q in [["grinder", "q_letter_grinder"], ["flowers", "q_letter_flowers"]]:
		if not await _in_hours(q[0]) or not await _meet(q[0]) or not await _scene(q[1], [], [0]):
			return false
	if not await use("tower_door") or not await _scene("q_letter_tower", ["sQ1_14"], [0]):
		return false
	await read()
	if world.engine.quest("letters") != "done":
		await fail("the letters: %s" % world.engine.quest("letters"))
		return false
	state("an errand")
	for iid in ["flower:lavender", "cutting:airship"]:
		if not await use(iid):
			return false
		step(4.0)
	if world.engine.found.size() < 2:
		await fail("nothing found")
		return false
	state("two finds")
	if not await use("house_door") or not await _there("house") or not await until(func(): return in_play("house"), 8.0):
		return false
	return true

## People have hours: whoever has gone home is there again tomorrow. She sleeps in her own bed until then, as a player would.
func _in_hours(id: String) -> bool:
	var folk = world.act2.city.folk
	if folk.at_post(id) and not await walk(world.area.spots[id][0], 2.2):      # (they may leave while she is on her way)
		await fail("cannot walk to where %s stands" % id)
		return false
	if folk.at_post(id):
		return true
	state("%s has gone home" % id)
	if not await use("house_door") or not await _there("house") or not await until(func(): return in_play("house"), 8.0):
		return false
	step(1.0)
	if not await use("bed") or not await _scene("bed", ["sY_38"]):
		return false
	if not await until(func(): return in_play("house"), 16.0) or absf(world.clock.hour - 8.0) > 0.5:
		await fail("she does not wake at eight (%.2f)" % world.clock.hour)
		return false
	step(1.0)
	state("a new day")
	if world.engine.dose_due() and world.act2.fight():           # the door reminds her once; she does as it says
		if not await use("front_door"):
			return false
		step(1.0)
		if world.area.id != "house" or world.mode != "play" or not await use("table"):
			await fail("the door does not remind her of the dose")
			return false
		step(3.0)
		if world.engine.dose_due():
			await fail("the dose is still due")
			return false
		state("the dose")
	if not await use("front_door") or not await _there("street") or not await until(func(): return in_play("street"), 8.0):
		return false
	if not await walk(world.area.spots[id][0], 2.2):
		await fail("cannot walk to where %s stands" % id)
		return false
	for i in 200:                                                # (60 s are an hour)
		if folk.at_post(id):
			break
		step(2.0)
		await process_frame
	if not folk.at_post(id):
		await fail("%s does not come to work (%.2f)" % [id, world.clock.hour])
		return false
	step(1.0)
	return true

func _roam_fed() -> bool:
	return await _roam()

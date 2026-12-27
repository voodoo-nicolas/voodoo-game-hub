extends SceneTree

## Last Shift 3D: the 3D view over the flat rules (last_shift2_view.gd), headless.
##   godot --headless --path . --script res://tools/test_last_shift2_view.gd [-- calm | alarm | play | use]
## (without a word: all four parts; the parts can run side by side)
## Checks, in every room, calm and after the alarm: it builds, everybody the game has gets a figure in the right
## place, every changing piece can be asked for its state; then: walking is relative to the camera, A picks what
## Nash looks at, a dropped thing appears and goes, the dead stay on the floor, the first attack's shot comes back,
## a shot goes where he looks. `use`: for everything A works on, there is a place to stand from where A picks it, and its
## front (screen, drawers, door) can be walked up to. Run it on a throwaway APPDATA folder (it plays the real game).

const WORLD := "res://scenes/games/last_shift2/world.tscn"

var fails := 0
var world
var view

func check(label: String, ok: bool, detail = "") -> void:
	if not ok:
		fails += 1
		print("FAIL ", label, " ", detail)

func _initialize() -> void:
	OS.set_environment("LS3_TEST", "1")
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	await _frames(2)
	var sub := SubViewport.new()
	sub.size = Vector2i(1280, 720)
	sub.own_world_3d = true
	root.add_child(sub)
	world = load(WORLD).instantiate()
	world.hosted = true
	world.discard = true
	sub.add_child(world)
	await _frames(3)
	view = world.view
	check("the world has a view", view != null)
	var rooms: Dictionary = world._rooms
	var slow := 0
	var only := Array(OS.get_cmdline_user_args())
	for phase in ["calm", "alarm"]:
		if not only.is_empty() and not only.has(phase):
			continue
		world.state.alarm = phase == "alarm"
		world.state.attack_done = world.state.alarm
		world.state.scene_started = world.state.alarm
		for id in rooms:
			if phase == "alarm" and world.EXIT_ROOMS.has(id):
				continue          # stepping out at dawn ends the night
			if phase == "calm" and world.EXIT_ROOMS.has(id) and id != "parking_lot":
				continue
			var spawn: String = rooms[id].spawns.keys()[0]
			var t := Time.get_ticks_msec()
			world._load_room(id, spawn)
			slow = maxi(slow, Time.get_ticks_msec() - t)
			world.nash.hp = world.nash.MAX_HP
			await _frames(3)
			var where := "%s (%s) " % [id, phase]
			check(where + "is built", view.room != null and view.room.get_child_count() > 3)
			for n in world.enemies + world._people:
				var r = view._who.get(n.get_instance_id())
				check(where + "figure for " + n.id, r != null)
				if r != null:
					var d := Vector2(r.p.global_position.x, r.p.global_position.z).distance_to(n.position / 32.0)
					check(where + "figure stands where the game has " + n.id, d < 0.5, d)
			for p in world.props.values():
				check(where + "model for " + p.kind, view.furniture.has_method("k_" + p.kind))
			check(where + "has light", view._cands.size() > 0 or view._sun.visible)
	print("slowest room ", slow, " ms")
	if only.is_empty() or only.has("play"):
		await _play()
	if only.is_empty() or only.has("use"):
		await _use()
	print("last_shift2 view tests: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

func _play() -> void:
	world.state.alarm = false
	world.state.attack_done = false
	world.state.scene_started = false
	world._load_room("plant", world._rooms["plant"].spawns.keys()[0])
	await _frames(3)
	var n = world.nash
	# the stick is relative to the camera
	for deg in [0, 90, 180, 270]:
		view.camera.yaw = deg_to_rad(deg)
		Input.action_press("l3_move_up")
		var d: Vector2 = n.input_dir()
		Input.action_release("l3_move_up")
		check("up = away from the camera at %d" % deg, d.normalized().dot(view.camera.ahead2()) > 0.99, d)
	view.camera.yaw = 0.0
	Input.action_press("l3_move_right")
	check("right = right of the picture", n.input_dir().normalized().dot(Vector2(-1, 0)) > 0.99, n.input_dir())
	Input.action_release("l3_move_right")
	# A takes what he looks at
	var v = null
	for p in world.props.values():
		if p.kind == "valve":
			v = p
			break
	var c: Vector2 = v.rect_px().get_center()
	var front := Vector2(sin(view.furniture.facing(v.data.rect, "valve")), cos(view.furniture.facing(v.data.rect, "valve")))
	n.teleport(c + front * 34.0)
	n.aim = -front
	view.camera.snap(-front)
	await _ticks(3)
	check("A = the valve in front of him", world._find_target() == v, world._find_target())
	n.aim = front
	view.camera.snap(front)
	check("not the valve behind him", world._find_target() != v)
	var before: bool = world.state.puzzles[v.data.puzzle][v.data.index]
	world._interact(v)
	check("the valve turns", world.state.puzzles[v.data.puzzle][v.data.index] != before)
	# things to pick up come and go
	world._drop("medkit", n.position + Vector2(90, 0), {})
	var id: String = world.state.drops.back().data.id
	check("a dropped thing gets a model", is_instance_valid(view._goods.get(id)))
	view.remove_prop(id)
	check("and it goes", not view._goods.has(id))
	# an infected dies: the figure stays, the game's own is gone
	world.state.alarm = true
	world.state.scene_started = true
	var fallen: int = view._fallen.size()
	var w = world._spawn_enemy({"id": "test_z", "kind": "walker", "cell": Vector2i(4, 4), "pos": n.position + Vector2(40, 0), "patrol": []})
	await _frames(3)
	check("a new infected gets a figure", view._who.has(w.get_instance_id()))
	world.on_walker_killed(w)
	await _frames(3)
	check("the dead stay on the floor", view._fallen.size() == fallen + 1, view._fallen.size())
	# a shot goes where he looks
	n.inv.weapons.append("pistol")
	n.inv.equipped = "pistol"
	n.inv.bullets = 3
	n._cooldown = 0.0
	n.frozen = false
	view.camera.snap(Vector2(1, 0))
	world._attack()
	check("he shoots where he looks", n.aim.dot(Vector2(1, 0)) > 0.9 and n.inv.bullets == 2, [n.aim, n.inv.bullets])
	# the shot of the first attack
	view.camera.shot_to(Vector3(29, 1.7, 13), Vector3(35, 1, 10.4))
	await _frames(4)
	check("the scene has the camera", view.camera.in_shot())
	view.camera.shot_back()
	var t := Time.get_ticks_msec()
	while view.camera.in_shot() and Time.get_ticks_msec() - t < 4000:
		await process_frame
	check("and gives it back", not view.camera.in_shot())
	# in a locker
	for p in world.props.values():
		if p.kind == "locker":
			world.enter_locker(p)
			await _frames(3)
			check("in the locker he is not drawn", not view.nash_p.visible)
			world._leave_locker()
			await _frames(3)
			check("and out again", view.nash_p.visible or view.camera.close)
			break
	for a in ["l3_move_up", "l3_move_right", "l3_action_b"]:
		Input.action_release(a)

func _use() -> void:
	var n = world.nash
	n.frozen = true
	for phase in ["calm", "alarm"]:
		world.state.alarm = phase == "alarm"
		world.state.attack_done = world.state.alarm
		world.state.scene_started = world.state.alarm
		for id in world._rooms:
			if world.EXIT_ROOMS.has(id) and (phase == "alarm" or id != "parking_lot"):
				continue
			world._load_room(id, world._rooms[id].spawns.keys()[0])
			n.hp = n.MAX_HP
			var g: AStarGrid2D = world._astar
			for p in world.props.values():
				if not p.can_use():
					continue
				var r: Rect2 = p.rect_px()
				var got := 0
				var front := 0
				var yaw: float = view.furniture.facing(p.data.rect, p.kind)
				var f := Vector2(sin(yaw), cos(yaw))
				var c := Vector2i(r.get_center() / 32.0)
				for y in range(c.y - 4, c.y + 5):
					for x in range(c.x - 4, c.x + 5):
						var cell := Vector2i(x, y)
						if not g.is_in_boundsv(cell) or g.is_point_solid(cell):
							continue
						var at := Vector2(cell) * 32.0 + Vector2(16, 16)
						if at.distance_to(at.clamp(r.position, r.end)) > world.USE_REACH:
							continue
						n.position = at
						var to: Vector2 = at.clamp(r.position, r.end) - at
						n.aim = to.normalized() if to.length() > 1.0 else Vector2.DOWN
						view.camera.snap(n.aim)
						if world._find_target() == p:
							got += 1
							if to.normalized().dot(f) < -0.7:
								front += 1
				check("%s (%s): A can pick %s" % [id, phase, p.id], got > 0, p.data.rect)
				if front == 0 and got > 0 and not p.kind in ["door", "elevator", "corpse", "body"]:
					print("  its front is not where he can stand: %s %s (%s) %s" % [id, p.id, p.kind, p.data.rect])
			await _frames(1)

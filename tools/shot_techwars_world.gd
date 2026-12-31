extends SceneTree

## Pictures of the TechWars 3D world without the hub (run by tools/techwars_lab.py).
## Steps: q0 q1 q2 (quality) · skull · zone0..zone4 (build that place) · lineup, bosses, arms (robots side by side) ·
## poster (the Landing's picture) · cards (one picture a place for the menus) ·
## view (from the cockpit) · walk (3 s of a fight) · fight (robots near) · up (over the field) · boom · lance · speed

var out := ""
var green := 0.25                # how far the Rustbloom has come (step g0 .. g9)
var bare := false                # no houses, no cars
var world
var engine
var quality := 1
var skin := "classic"
var zone := 0
var no := 0
var _seed := -1

var alive := 0
var was := 0
var still := 0

## A script fault ends a coroutine without a word: stop after 20 s in which nothing happened.
func _process(_dt: float) -> bool:
	still = still + 1 if alive == was else 0
	was = alive
	if Time.get_ticks_msec() - alive > 20000 and still > 100:   # frames too: one frame that builds shaders can take long
		print("ERROR: stuck, stopped")
		quit(1)
	return false

func _initialize() -> void:
	alive = Time.get_ticks_msec()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)      # or every time is rounded up to the screen's own beat
	for f in ["look", "build", "fx", "parts", "robot", "map", "engine", "world"]:
		var g = load("res://scripts/games/techwars/techwars_%s.gd" % f)
		if g == null or not g.can_instantiate():
			quit(1)
			return
	out = OS.get_cmdline_user_args()[0]
	_run(OS.get_cmdline_user_args()[1].split(","))

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(nm: String) -> void:
	no += 1
	alive = Time.get_ticks_msec()
	await _wait(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("%02d_%s.png" % [no, nm]))
	print("SHOT ", nm)

func _build(arms: Array = ["autocannon", "missiles"], mission: int = -1) -> void:
	var W = load("res://scripts/games/techwars/techwars_world.gd")
	var E = load("res://scripts/games/techwars/techwars_engine.gd")
	if world != null:
		world.queue_free()
		await _wait(2)
	engine = E.new()
	engine.begin(mission, zone, 1, _seed if _seed >= 0 else 11 + zone, arms, {"crate": mission >= 0})
	if bare:
		engine.map.boxes.clear()
		for sq in engine.map._in:
			sq.clear()
		engine.map.cars.clear()
	world = W.new()
	root.add_child(world)
	world.green = green
	world.build(engine, skin, quality, W.Data.PAINTS[0])
	var t := Time.get_ticks_msec()
	var worst := 0
	while true:
		var a := Time.get_ticks_msec()
		var job := str((world._jobs[0] as Callable).get_method()) if not world._jobs.is_empty() else ""
		var had: int = world.stage.get_child_count()
		var go: bool = world.build_step()
		for i in range(had, world.stage.get_child_count()):
			world.stage.get_child(i).set_meta("job", job)
		worst = maxi(worst, Time.get_ticks_msec() - a)
		if not go:
			break
	print("TIME build %d ms, longest step %d ms" % [Time.get_ticks_msec() - t, worst])
	world.cam.make_current()
	world.sync(0.016)
	await _wait(3)

func _go(secs: float, act: Callable = Callable()) -> void:
	var dt := 1.0 / 30.0
	for i in int(secs / dt):
		if act.is_valid():
			act.call()
		world.show_events(engine.step(dt))
		world.sync(dt)
		if i % 3 == 0:
			await process_frame

func _place(kind: String, p: Vector3, yaw: float) -> Dictionary:
	var r: Dictionary = engine._spawn(kind, p)
	r.pos = p + Vector3(0, 8.0 if kind == "drone" else 0.0, 0)
	r.state = "walk"
	r.yaw = yaw
	return r

func _look(p: Vector3) -> void:
	var d: Vector3 = p - engine.eye()
	engine.yaw = atan2(-d.x, -d.z)
	engine.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _run(steps: Array) -> void:
	await _wait(2)
	root.msaa_3d = Viewport.MSAA_2X
	for s in steps:
		alive = Time.get_ticks_msec()
		match str(s):
			"q0", "q1", "q2":
				quality = int(str(s).right(1))
			"skull":
				skin = "voodoo"
			"g0", "g3", "g9":
				green = int(str(s).right(1)) / 9.0
			"goal":
				engine.robots.clear()
				var way := Vector3(sin(engine.yaw), 0, cos(engine.yaw)) * -9.0
				engine.spec = {"type": "go", "waves": [{}], "points": 1}
				engine.points = [engine.pos + way + Vector3(2.0, 0, 0)]
				engine.point_i = 0
				await _go(0.5)
				await _shot("goal")
				engine.points[0] = engine.pos + way * 0.5
				await _go(0.3)
				world.show_events([{"e": "point", "n": 1, "of": 2, "p": engine.points[0], "bloom": true}])
				for i in 8:
					world.sync(0.04)
				await _shot("gathered")
			"story0", "story1", "story2", "story3", "story":
				var a := 0 if s == "story" else int(str(s).right(1)) * 4
				for n in range(a, 16 if s == "story" else a + 4):
					no = n - 1
					await _chapter(n)
			"z0", "z4":
				zone = int(str(s).right(1))
			"zone0", "zone1", "zone2", "zone3", "zone4":
				zone = int(str(s).right(1))
				await _build()
				await _shot("%s_start" % s)
			"land0", "land1", "land2", "land3", "land4":       # the giant of that place, and a street with shops and cars
				zone = int(str(s).right(1))
				await _build()
				engine.robots.clear()
				engine.wave_wait = 99.0
				engine.pos = Vector3(18, 0, -36) if zone in [0, 2, 4] else Vector3(-18, 0, -36)
				_look(load("res://scripts/games/techwars/techwars_build.gd").LAND[zone] + Vector3(0, 34, 0))
				await _go(0.3)
				await _shot("land%d" % zone)
				for b in engine.map.boxes:
					if b.k in ["tower", "low"] and b.a.y < 1.0 and b.b.x - b.a.x > 11.0 and absf(b.a.x) < 60.0:
						var c: Vector3 = (b.a + b.b) * 0.5
						engine.pos = engine.map.push_out(Vector3(c.x + 9.0, 0, b.b.z + 13.0), 1.5, 4.6)
						_look(Vector3(c.x, minf(b.b.y, 9.0), b.b.z))
						await _go(0.2)
						await _shot("shops%d" % zone)
						break
			"new":                                             # the machines of pack 4
				await _build()
				engine.robots.clear()
				var list := ["roller", "ghost", "sniper", "welder", "howitzer", "static", "umbrella", "tank", "hauler", "bomber"]
				for i in list.size():
					var r := _place(list[i], Vector3((i % 5 - 2) * 6.2, 0, 98.0 - (i / 5) * 9.0), PI + 0.45)
					r.sees = true
					if r.air:
						r.pos.y = 4.5 if list[i] == "welder" else 8.0
				world.free_cam = true
				world.hands.visible = false
				world.cam.position = Vector3(0, 5.2, 115)
				world.cam.rotation = Vector3(-0.10, 0, 0)
				world.cam.fov = 62
				for i in 12:
					world.sync(0.05)
				await _shot("new")
				world.hands.visible = true
				world.free_cam = false
			"new6":                                            # the machines of pack 6
				await _build()
				engine.robots.clear()
				var list := ["mite", "hopper", "wreck", "digger", "jet", "coil", "hurler", "hive", "grunt", "wreck"]
				for i in list.size():
					var r := _place(list[i], Vector3((i % 5 - 2) * 6.6, 0, 100.0 - (i / 5) * 9.0), PI + 0.55)
					r.sees = true
					r.hid = 0.0
					r.deep = 0.0
					r.sleep = i == 9
					if list[i] == "digger":
						r.act = "up"
						r.act_t = 3.5
					if list[i] == "jet":
						r.pos.y = 1.6
				engine.robots.erase(engine.robots[8])
				var cap: Dictionary = engine._spawn("grunt", Vector3(6.6, 0, 91), true)
				cap.pos.y = 0.0
				cap.state = "walk"
				cap.yaw = PI + 0.55
				world.free_cam = true
				world.hands.visible = false
				world.cam.position = Vector3(0, 6.4, 117)
				world.cam.rotation = Vector3(-0.16, 0, 0)
				world.cam.fov = 62
				for i in 30:
					world.sync(0.05)
				await _shot("new6a")
				for r in engine.robots:                        # in the middle of what they do
					r.act = {"mite": "bite", "hopper": "leap", "wreck": "charge", "coil": "arc", "hurler": "hurl", "hive": "brood", "digger": "up"}.get(r.kind, "")
					r.act_t = {"hopper": 0.5, "hurler": 0.7, "coil": 1.2, "digger": 3.4, "mite": 0.15, "wreck": 0.6, "hive": 0.5}.get(r.kind, 0.0)
					r.v = Vector3(0, 0, 3)
					if r.kind == "hopper":
						r.pos.y = 2.4
						r.aim = r.pos + Vector3(3, -2.4, 6)
					if r.kind == "hurler":
						r.holds = 0
				world.cam.position = Vector3(-6, 4.6, 112)
				world.cam.fov = 58
				for i in 14:
					world.sync(0.03)
				await _shot("new6b")
				world.hands.visible = true
				world.free_cam = false
			"suits":                                           # builds side by side, front and back
				await _build()
				engine.robots.clear()
				world.free_cam = true
				world.hands.visible = false
				var D = world.Data
				var sets := [
					[{"head": "visor", "torso": "pilot", "back": "pack", "legs": "strider"}, ["autocannon", "missiles"], 0],
					[{"head": "hawk", "torso": "cage", "back": "wings", "legs": "runner"}, ["railgun", "beam"], 1],
					[{"head": "horn", "torso": "bunker", "back": "drum", "legs": "pillar"}, ["mortar", "doomsday"], 2],
					[{"head": "owl", "torso": "twin", "back": "radiator", "legs": "quad"}, ["plasma", "flamer"], 3],
					[{"head": "visor", "torso": "twin", "back": "hive", "legs": "hover"}, ["swarm", "scatter"], 4]]
				for turn in 2:
					var made := []
					for i in 5:
						var n = world.Robot.new()
						world.stage.add_child(n)
						var c: Dictionary = D.PAINTS[sets[i][2] % D.PAINTS.size()]
						n.setup_suit(sets[i][0], sets[i][1], world.look, quality > 1, Color(c.col), Color(c.trim))
						n.follow({"pos": Vector3((i - 2) * 4.6, 0, 98), "yaw": PI + 0.5 if turn == 0 else 0.5, "v": Vector3(0, 0, 3) if turn == 1 else Vector3.ZERO, "hit_t": 9.0, "state": "walk", "hp": 1.0, "max": 1.0, "stun": 0.0, "act": "", "act_t": 0.0, "slow": 1.0, "sees": true, "boss": false}, 0.3, Vector3.ZERO)
						made.append(n)
					world.cam.position = Vector3(0, 3.0, 112)
					world.cam.rotation = Vector3(-0.02, 0, 0)
					world.cam.fov = 56
					for i in 4:
						world.sync(0.05)
					await _shot("suits%d" % turn)
					for n in made:
						n.queue_free()
				world.hands.visible = true
				world.free_cam = false
			"fall":                                            # a tower comes down beside you
				await _build()
				engine.robots.clear()
				engine.wave_wait = 99.0
				var best := -1
				for i in engine.map.boxes.size():
					var b: Dictionary = engine.map.boxes[i]
					var c: Vector3 = (b.a + b.b) * 0.5
					if b.a.y < 1.0 and b.b.y > 13.0 and b.k in ["tower", "block", "stack"] and (best < 0 or c.distance_to(engine.pos) < ((engine.map.boxes[best].a + engine.map.boxes[best].b) * 0.5).distance_to(engine.pos)):
						best = i
				var b: Dictionary = engine.map.boxes[best]
				var o: Vector3 = (b.a + b.b) * 0.5
				var d := Vector3(0, 0, 1)
				engine.pos = engine.map.push_out(Vector3(o.x + 26.0, 0, o.z + 24.0), 1.5, 4.6)
				_look(Vector3(o.x, b.b.y * 0.35, o.z + 4.0))
				await _go(0.2)
				await _shot("fall0")
				engine._knock(best, 99999.0, d)
				await _go(0.9)
				await _shot("fall1")
				await _go(1.0)
				await _shot("fall2")
				await _go(3.0)
				await _shot("fall3")
			"canal", "bridge", "road":
				for sd in 60:
					var M = load("res://scripts/games/techwars/techwars_map.gd")
					var mm = M.new(zone, sd, false)
					if s == "road" and mm.boxes.any(func(b): return b.k == "road") or s != "road" and absf(mm.canal) < 100.0:
						_seed = sd
						break
				await _build()
				_seed = -1
				engine.robots.clear()
				engine.wave_wait = 99.0
				if s == "road":
					var z := 0.0
					for b in engine.map.boxes:
						if b.k == "road":
							z = (b.a.z + b.b.z) * 0.5
					engine.pos = Vector3(-36, 0, z + 30.0)
					_look(Vector3(0, 7, z))
				else:
					engine.pos = Vector3(-14, 0, engine.map.canal + 13.0)
					_look(Vector3(0, 0.5, engine.map.canal))
				await _go(0.3)
				await _shot(str(s))
			"gates0", "gates1", "gates2", "gates3", "gates4":  # a mission that begins outside the wall: from above, and at each way in
				zone = int(str(s).right(1))
				var D = load("res://scripts/games/techwars/techwars_data.gd")
				var mis := zone * 15
				while not D.sneak(mis):
					mis += 1
				await _build(["autocannon", "missiles"], mis)
				world.free_cam = true
				world.hands.visible = false
				world.show_entries(true)
				for i in 3:
					world.sync(0.05)
				await _shot("gates%d_above" % zone)
				world.show_entries(false)
				world.hands.visible = true
				world.free_cam = false
				for k in 3:
					engine.robots.clear()
					engine.enter(k)
					for i in 3:
						world.show_events(engine.step(0.03))
						world.sync(0.05)
					await _shot("gates%d_%d" % [zone, k])
			"out0", "out1", "out2", "out3", "out4":            # the open land
				zone = int(str(s).right(1))
				await _build()
				engine.robots.clear()
				engine.wave_wait = 99.0
				for k in 2:
					engine.pos = engine.map.push_out([Vector3(60, 0, 172), Vector3(-172, 0, -70)][k], 1.5, 4.6)
					_look([Vector3(-40, 6, 130), Vector3(-130, 6, 60)][k])
					await _go(0.2)
					await _shot("out%d_%d" % [zone, k])
			"night":
				await _build(["autocannon", "missiles"], [5, 20, 37, 51, 67][zone])
				engine.robots.clear()
				_place("grunt", engine.pos + Vector3(-4, 0, -22), PI)
				_place("brute", engine.pos + Vector3(7, 0, -34), PI)
				await _go(0.2)
				await _shot("night_dark")
				engine.nv = true
				await _go(0.6)
				await _shot("night_nv")
			"over":
				await _build()
				await _go(1.5)
				engine.over_t = 7.0
				await _go(2.0)
				await _shot("over")
			"lineup", "bosses":
				await _build()
				engine.robots.clear()
				var list: Array = ["skitter", "grunt", "lancer", "warden", "brute", "turret", "drone"] if s == "lineup" else ["king", "claw", "furnace", "widow", "foreman", "ace"]
				var step := 4.4 if s == "lineup" else 13.0
				for i in list.size():
					var r := _place(list[i], Vector3((i - (list.size() - 1) * 0.5) * step, 0, 96), PI + 0.45)
					r.sees = true
					if list[i] == "drone":
						r.pos.y = 5.0
				world.free_cam = true
				world.hands.visible = false
				world.cam.position = Vector3(0, 3.6, 96 + (17 if s == "lineup" else 44))
				if s == "bosses":
					world.cam.position.y = 9.0
				world.cam.rotation = Vector3(-0.02, 0, 0)
				world.cam.fov = 60
				for i in 12:
					world.sync(0.05)
				await _shot(str(s))
				world.hands.visible = true
				world.free_cam = false
			"arms":
				for a in [["autocannon", "missiles"], ["scatter", "flamer"], ["railgun", "beam"], ["plasma", "mortar"]]:
					await _build(a)
					await _shot("arms_" + a[0])
			"poster":
				await _build()
				engine.robots.clear()
				world.free_cam = true
				world.hands.visible = false
				var o: Vector3 = engine.pos
				var suit = world.Robot.new()
				world.add_child(suit)
				suit.setup_suit(world.Data.START_BUILD, ["autocannon", "missiles"], world.look, quality > 1, Color(world.paint.col), Color(world.paint.trim))
				suit.position = o + Vector3(-2.5, 0, -6.4)
				suit.rotation.y = -0.55
				suit.j.arm_r.rotation.x = 0.80
				suit.j.arm_l.rotation.x = 0.35
				suit.j.arm_l.rotation.z = -0.12
				for q in [["king", 9.0, -62.0], ["grunt", 2.0, -26.0], ["skitter", 6.0, -19.0], ["brute", 13.0, -36.0]]:
					var r := _place(q[0], o + Vector3(q[1], 0, q[2]), PI + 0.1)
					r.sees = true
				var dn := _place("drone", o + Vector3(7, 0, -30), PI)
				dn.pos.y = 11.0
				world.cam.position = o + Vector3(1.4, 1.15, 1.2)
				world.cam.rotation = Vector3(0.20, 0.03, 0)
				world.cam.fov = 56
				for i in 16:
					world.sync(0.05)
				world.fx.boom(o + Vector3(15, 2.0, -46), 7.0)
				for i in 4:
					world.sync(0.05)
				await _shot("poster")
				suit.queue_free()
				world.free_cam = false
				world.hands.visible = true
			"cards":
				for z in 5:
					zone = z
					await _build()
					engine.robots.clear()
					world.free_cam = true
					world.hands.visible = false
					var o: Vector3 = engine.pos
					var who: Array = [["grunt", "skitter"], ["warden", "drone"], ["brute", "turret"], ["lancer", "grunt"], ["ace", "brute"]][z]
					for i in 2:
						var r := _place(who[i], o + Vector3([-8.0, -1.0][i], 0, [-17.0, -31.0][i]), PI + [0.5, 0.2][i])
						r.sees = true
						if who[i] == "drone":
							r.pos.y = 8.0
					world.cam.position = o + Vector3(1.0, 6.5, 3.0)
					world.cam.rotation = Vector3(-0.03, 0.10, 0)
					world.cam.fov = 62
					for i in 14:
						world.sync(0.05)
					await _shot("card%d" % z)
				world.free_cam = false
				world.hands.visible = true
			"view":
				_look(Vector3(0, 4, 0))
				world.sync(0.03)
				await _shot("view")
			"burn":                                     # the fires, the ground at your feet, the horizon
				await _build()
				world.free_cam = true
				var f: Array = world.Life.fires(engine.map, zone, engine.pos)
				for i in mini(2, f.size()):
					var o: Vector3 = f[i][0]
					world.cam.position = o + Vector3(3.5, 3.2, 8.0 if engine.map.floor_at(o.x + 3.0, o.z + 6.0, 50.0) < 0.1 else -8.0)
					world.cam.look_at(o + Vector3(0, 1.0, 0))
					await _wait(6)
					await _shot("burn%d_%d" % [zone, i])
				world.cam.position = Vector3(20, 46, 60)
				world.cam.rotation = Vector3(-0.02, 0.4, 0)
				await _wait(6)
				await _shot("horizon%d" % zone)
			"up":
				world.free_cam = true
				world.hands.visible = false
				world.cam.position = Vector3(110, 110, 215)
				world.cam.look_at(Vector3(0, 0, 0))
				world.sync(0.03)
				await _shot("up")
				world.free_cam = false
				world.hands.visible = true
			"fight":
				engine.robots.clear()
				engine.yaw = 0.0
				var f := Vector3(0, 0, -1)
				var a: Vector3 = engine.pos + f * 22.0
				var sd := Vector3(1, 0, 0)
				_place("grunt", a, 0)
				_place("brute", a + sd * 7.0 + f * 8.0, 0)
				_place("skitter", a - sd * 5.0 - f * 6.0, 0)
				_place("lancer", a - sd * 9.0 + f * 12.0, 0)
				_look(a + Vector3(0, 3, 0))
				await _go(1.2, func(): engine.trigger = [true, false])
				await _shot("fight")
				engine.trigger = [true, true]
				await _go(0.5)
				await _shot("fight2")
				engine.trigger = [false, false]
				await _go(0.6)
				await _shot("fight3")
			"boom":
				for r in engine.robots.duplicate():
					if r.state != "dead":
						engine._harm(r, "core", 9999.0, engine.middle(r))
				await _go(0.25)
				await _shot("boom")
				await _go(1.0)
				await _shot("boom_later")
			"lance":
				engine.robots.clear()
				engine.yaw = 0.0
				var r := _place("lancer", engine.pos + Vector3(3, 0, -26), PI)
				r.sees = true
				_look(engine.middle(r))
				engine._begin(r, "lance", 1.0)
				await _go(0.8)
				await _shot("lance_aim")
				await _go(0.25)
				await _shot("lance")
			"cost":                                            # what each part of the world costs the graphics chip: switched off in turns
				var vp := root.get_viewport_rid()
				RenderingServer.viewport_set_measure_render_time(vp, true)
				engine.robots.clear()
				engine.wave_wait = 999.0
				var jobs := ["", "nothing off"]
				for c in world.stage.get_children():
					if c is GeometryInstance3D and c.visible and not c.get_meta("job", "?") in jobs:
						jobs.append(c.get_meta("job", "?"))
				var had := {}
				for turn in 2:                                    # two rounds, the lower one counts: a busy PC harms all alike
					for j in jobs:
						var off := []
						for c in world.stage.get_children():
							if c is GeometryInstance3D and c.visible and (c.get_meta("job", "?") == j or j == ""):
								off.append(c)
								c.visible = false
						var gpu := []
						for i in 7:
							world.sync(0.016)
							await process_frame
							if i > 3:
								gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
						gpu.sort()
						had[j] = had.get(j, []) + [gpu[1]]
						for c in off:
							c.visible = true
						alive = Time.get_ticks_msec()
				for j in jobs:
					had[j].sort()
					print("TIME off: %-16s %.1f ms" % [j if j != "" else "everything", had[j][0]])
			"count":                                    # thousands of triangles by who made them; also the nearest slices of houses by kind
				var by := {}
				for c in world.stage.get_children():
					if not c is GeometryInstance3D:
						continue
					var me: Mesh = c.multimesh.mesh if c is MultiMeshInstance3D else (c.mesh if c is MeshInstance3D else null)
					if me == null:
						continue
					var k: float = me.get_faces().size() / 3.0 * (c.multimesh.instance_count if c is MultiMeshInstance3D else 1)
					var who: String = c.get_meta("by", "?")
					by[who] = by.get(who, 0.0) + k
				for w in by:
					print("TIME corners q%d %s: %.1f" % [quality, w, by[w] / 1000.0])
				var ps := {}
				for q in engine.map.posts:
					ps[q.k] = ps.get(q.k, 0) + 1
				for k in ps:
					ps[k] = [ps[k], world.Build.post(k, zone, world.look, quality > 0).get_faces().size() / 3]
				print("TIME cposts ", ps)
				print("TIME cgiant ", world.Robot.meshes("king", false))
				var kinds := {}
				var B = load("res://scripts/games/techwars/techwars_build.gd")
				for b in engine.map.boxes:
					var m = _maker()
					B.dress(m, b, world.look, quality > 0)
					var x: Array = kinds.get(b.k, [0, 0])
					kinds[b.k] = [x[0] + 1, x[1] + m.idx.size() / 3]
				print("TIME houses ", kinds)
			"where":                                    # what a frame is spent on: everything, then without one thing at a time
				var vp := root.get_viewport_rid()
				RenderingServer.viewport_set_measure_render_time(vp, true)
				root.scaling_3d_scale = world.fine(Vector2(root.size), quality)
				print("SIZE %s scale %.2f" % [root.size, root.scaling_3d_scale])
				world.sync(0.033)
				var groups := {"all": [], "ground": [], "city": [], "sky": [], "near": Array(world._near.duplicate(), TYPE_NIL, "", null), "arms": [world.hands], "rest": [], "empty": [world.stage, world.hands], "again": []}
				for c in world.stage.get_children():
					if not c is GeometryInstance3D:
						continue
					if c.name.begins_with("Ground"): groups.ground.append(c)
					elif c.name == "Sky": groups.sky.append(c)
					elif c.material_override == world._city: groups.city.append(c)
					elif not groups.near.has(c): groups.rest.append(c)
				for g in groups:
					for c in groups[g]:
						c.visible = false
					var ms := []
					for i in 26:
						await process_frame
						alive = Time.get_ticks_msec()
						if i > 5:
							ms.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
					ms.sort()
					print("TIME without %s: %.1f ms" % [g, ms[ms.size() / 2]])
					for c in groups[g]:
						c.visible = true
			"speed":
				var n := 0
				root.scaling_3d_scale = clampf(sqrt([360000.0, 640000.0, 2600000.0][quality] / float(root.size.x * root.size.y)), 0.4, 1.0)      # as in the game
				var t0 := Time.get_ticks_usec()
				var cpu := 0
				var vp := root.get_viewport_rid()
				RenderingServer.viewport_set_measure_render_time(vp, true)
				var gpu := []
				while Time.get_ticks_usec() - t0 < 5000000:
					var a := Time.get_ticks_usec()
					engine.look(0.004, 0)
					world.show_events(engine.step(0.033))
					world.sync(0.033)
					cpu += Time.get_ticks_usec() - a
					n += 1
					await process_frame
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				gpu.sort()                                      # the middle one: other programs do not count so much
				print("TIME speed q%d: graphics chip %.1f ms a frame, %.1f frames a second, own work %.2f ms a frame, %d draw calls, %d thousand corners" % [quality, gpu[gpu.size() / 2], n / 5.0, cpu / 1000.0 / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	quit()

# ================================================================ the pictures of the story (games/techwars/story/)

var _set: Node3D

func _maker():
	return load("res://scripts/games/techwars/techwars_look.gd").Maker.new()

func _stand(m, real: bool = true) -> void:
	var n: MeshInstance3D = world._mesh(m.mesh(), world._city, real)
	n.name = "Set"

func _sky(high: String, middle: String, low: String, stars: float) -> void:
	var m: ShaderMaterial = world.stage.get_node("Sky").material_override
	for k in [["high", high], ["middle", middle], ["low", low]]:
		m.set_shader_parameter(k[0], Color(k[1]))
	m.set_shader_parameter("stars", stars)

## A fallen machine at p (x, z), its lights out.
func _wreck(kind: String, p: Vector3, yaw: float) -> void:
	var r := _place(kind, p, yaw)
	r.pos.y = 0.0
	r.state = "dead"
	r.dead_t = 20.0

func _suit(p: Vector3, yaw: float, arms: float = 0.35):
	var suit = world.Robot.new()
	world.stage.add_child(suit)
	suit.setup("hero", world.look, quality > 1, Color(world.paint.col), Color(world.paint.trim))
	suit.position = p
	suit.rotation.y = yaw
	suit.j.arm_r.rotation.x = arms
	suit.j.arm_l.rotation.x = arms * 0.6
	return suit

func _chapter(n: int) -> void:
	alive = Time.get_ticks_msec()
	var B = load("res://scripts/games/techwars/techwars_bloom.gd")
	zone = [0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 3, 3, 4, 4, 4, 0][n]
	bare = n in [11, 15]
	green = [0.0, 0.1, 0.5, 1.0, 0.2, 0.9, 1.0, 0.0, 0.2, 0.3, 0.0, 0.1, 0.0, 0.0, 0.2, 0.0][n]
	seed(n + 3)
	await _build()
	bare = false
	engine.robots.clear()
	engine.yaw = 0.0
	world.free_cam = true
	world.hands.visible = false
	var o: Vector3 = engine.pos
	var m = _maker()
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 17 + 4
	var dirt: Color = world._dirt()
	var cam := Vector3(0, 2.0, 6.0)
	var to := Vector3(0, 1.4, -4.0)
	var fov := 50.0
	match n:
		0:                                             # one flower in a wrecked car
			world._mesh(world.Build.car(0, world.look), world._city, true).transform = Transform3D(Basis(Vector3.UP, 0.7), o + Vector3(-0.6, 0, -4.0))
			B.soil(m, o + Vector3(0.6, 0, -2.8), 1.5, rng, dirt)
			B.flower(m, o + Vector3(0.55, 0.05, -2.7), 2.1, rng)
			for i in 4:
				B.tuft(m, o + Vector3(0.5 + rng.randf_range(-0.9, 0.9), 0.05, -2.6 + rng.randf_range(-0.6, 0.6)), 0.5, rng)
			cam = Vector3(1.6, 1.0, 1.8)
			to = Vector3(0.1, 1.5, -4.0)
		1:                                             # the barrel
			m.paint(Color("3c5a62"), 1.0).tube(o + Vector3(0, 0.62, -2.6), 0.55, 0.55, 1.24, 1, 18, false)
			for i in 3:
				m.paint(Color("2a3f46"), 1.0).tube(o + Vector3(0, 0.12 + i * 0.52, -2.6), 0.58, 0.58, 0.08, 1, 18, false)
			m.paint(Color("20160e"), 11.0).tube(o + Vector3(0, 1.12, -2.6), 0.53, 0.53, 0.1, 1, 18)
			for i in 5:
				B.flower(m, o + Vector3(rng.randf_range(-0.28, 0.28), 1.15, -2.6 + rng.randf_range(-0.28, 0.28)), rng.randf_range(0.7, 1.25), rng)
			for i in 7:
				world.Build._drum(m, o + Vector3(rng.randf_range(-6, 6), 0, -9.0 + rng.randf_range(-3, 2)), rng)
			cam = Vector3(1.3, 1.9, 1.1)
			to = Vector3(0.2, 1.5, -4.0)
		2:                                             # rows in the school yard, the bus behind
			for r in 4:
				B.soil(m, o + Vector3(-3.4 + r * 2.2, 0, -6.0), 1.0, rng, dirt)
				for c in 3:
					if r == 3 and c == 2:
						continue
					B.soil(m, o + Vector3(-3.4 + r * 2.2, 0, -2.6 - c * 2.4), 0.95, rng, dirt)
					B.flower(m, o + Vector3(-3.4 + r * 2.2, 0.05, -2.6 - c * 2.4), rng.randf_range(0.8, 1.5), rng)
			m.paint(Color("d99a12"), 0.0).plate(o + Vector3(1.0, 2.0, -13.0), Vector3(11.0, 2.6, 2.8), 0.2)
			m.paint(Color("1a1c1e"), 9.0)
			for i in 6:
				m.box(o + Vector3(-3.4 + i * 1.7, 2.6, -11.58), Vector3(1.3, 0.9, 0.06))
			for i in 2:
				m.paint(Color("141414"), 1.0).tube(o + Vector3(-2.6 + i * 7.0, 0.7, -11.7), 0.7, 0.7, 0.5, 2, 14)
			cam = Vector3(-2.6, 2.5, 2.8)
			to = Vector3(0.4, 1.3, -7.0)
		3:                                             # the last bloom before the road to the sea
			_suit(o + Vector3(-2.2, 0, -7.0), 0.2)
			B.patch(m, o + Vector3(1.8, 0, -3.4), 2.6, 12, 1.5, rng, dirt)
			cam = Vector3(1.4, 1.7, 2.6)
			to = Vector3(-0.6, 2.4, -9.0)
		4:                                             # the Red Ace, down
			_wreck("ace", o + Vector3(-1.2, 0, -7.0), PI + 0.4)
			B.patch(m, o + Vector3(1.9, 0, -4.2), 1.1, 3, 1.2, rng, dirt)
			cam = Vector3(1.8, 2.0, 1.4)
			to = Vector3(-0.2, 0.9, -6.0)
		5:                                             # the Claw, all pink
			_wreck("claw", o + Vector3(0, 0, -16.0), PI + 0.5)
			for i in 9:
				var a := TAU * i / 9.0
				B.patch(m, o + Vector3(cos(a) * 6.5, 0, -15.0 + sin(a) * 5.0), 1.9, 7, 1.7, rng, dirt)
			cam = Vector3(-2.0, 3.0, 2.0)
			to = Vector3(0.6, 1.8, -14.0)
		6:                                             # boats with seeds
			for i in 3:
				var at := o + Vector3([-3.2, 3.4, 0.4][i], 0.2, [-8.0, -12.0, -20.0][i])
				m.at = Transform3D(Basis(Vector3.UP, [0.4, -0.3, 0.2][i] + PI), at)
				m.paint([Color("8a3420"), Color("2f5f78"), Color("b8a88a")][i], 1.0).plate(Vector3(0, 0.6, 0), Vector3(2.8, 1.2, 7.5), 0.3, Vector2(1.25, 1.12))
				m.paint(Color("d8d0c0"), 3.0).plate(Vector3(0, 2.0, 2.0), Vector3(1.8, 1.8, 2.0), 0.1)
				m.paint(Color("121416"), 9.0).box(Vector3(0, 2.3, 0.97), Vector3(1.4, 0.7, 0.06))
				m.paint(Color("4a443e"), 1.0).box(Vector3(0, 4.0, 2.0), Vector3(0.1, 2.6, 0.1))
				for k in 7:
					B.flower(m, Vector3(rng.randf_range(-0.9, 0.9), 1.1, rng.randf_range(-3.0, 0.2)), rng.randf_range(0.8, 1.4), rng)
				m.at = Transform3D.IDENTITY
			cam = Vector3(1.0, 2.6, 2.6)
			to = Vector3(-0.4, 1.7, -10.0)
		7:                                             # the oven of the Smelters
			_wreck("smelter", o + Vector3(3.4, 0, -12.0), PI - 0.5)
			m.paint(Color("2c2624"), 7.0).plate(o + Vector3(-3.0, 4.0, -13.0), Vector3(8.0, 8.0, 5.0), 0.4, Vector2(0.86, 0.9))
			m.paint(Color("ff7a1c"), 2.0).plate(o + Vector3(-3.0, 2.2, -10.42), Vector3(3.4, 2.4, 0.2), 0.1)
			m.paint(Color("171412"), 1.0)
			for i in 6:
				m.box(o + Vector3(-4.4 + i * 0.56, 2.2, -10.25), Vector3(0.12, 2.6, 0.12))
			for i in 5:
				B.flower(m, o + Vector3(-1.0 + rng.randf_range(-1.6, 1.6), 0.0, -7.6 + rng.randf_range(-1.0, 1.0)), rng.randf_range(0.7, 1.1), rng)
			cam = Vector3(-0.6, 2.0, 1.0)
			to = Vector3(-0.4, 2.6, -10.0)
		8:                                             # one bloom, and the fire out
			B.patch(m, o + Vector3(0.9, 0, -3.0), 1.0, 2, 2.0, rng, dirt)
			_suit(o + Vector3(-2.8, 0, -9.0), 0.1)
			_sky("060a18", "141a34", "3a2a3c", 1.0)
			world._ground.set_shader_parameter("pool", 0.0)
			cam = Vector3(1.1, 0.9, 1.4)
			to = Vector3(-0.4, 2.7, -8.0)
		9:                                             # the road north
			_suit(o + Vector3(0.9, 0, -8.0), 0.0)
			for i in 5:
				B.flower(m, o + Vector3(-2.2 + rng.randf_range(-0.9, 0.9), 0.0, -3.4 + rng.randf_range(-0.7, 0.7)), rng.randf_range(0.5, 1.0), rng)
			cam = Vector3(-1.2, 1.9, 1.6)
			to = Vector3(0.0, 3.0, -12.0)
		10:                                            # the second Ace, half under snow
			_wreck("ace", o + Vector3(0.6, 0, -6.6), PI - 0.6)
			m.paint(Color("e6eef4"), 6.0).rock(o + Vector3(1.4, 0, -7.4), Vector3(6.5, 1.3, 4.5), rng, 0.08, 10, 5)
			B.flower(m, o + Vector3(-1.5, 0.0, -3.4), 1.35, rng)
			m.at = Transform3D(Basis.from_euler(Vector3(0.10, 0.5, 0.0)), o + Vector3(-0.6, 0.12, -3.0))
			m.paint(Color("e8dcc0"), 3.0).box(Vector3.ZERO, Vector3(0.9, 0.03, 0.62))
			m.at = Transform3D.IDENTITY
			cam = Vector3(-0.8, 1.7, 0.6)
			to = Vector3(0.1, 0.8, -5.0)
		11:                                            # the seed vault
			m.paint(Color("8fa6b6"), 7.0).box(o + Vector3(0, -0.02, -14), Vector3(9.0, 0.1, 34.0))
			m.paint(Color("56707f"), 7.0).box(o + Vector3(0, 7.0, -14), Vector3(9.6, 0.4, 34.0))
			for s in [-1, 1]:
				m.paint(Color("3e5564"), 7.0).box(o + Vector3(s * 4.6, 3.5, -14), Vector3(0.4, 7.2, 34.0))
				for i in 9:
					for k in 4:
						var p := o + Vector3(s * 3.9, 0.9 + k * 1.5, 0.5 - i * 3.0)
						m.paint(Color("2a343c"), 1.0).box(p - Vector3(0, 0.5, 0), Vector3(1.2, 0.12, 2.8))
						for q in 4:
							m.paint([Color("ffc860"), Color("8fd8ff"), Color("a8e070"), Color("ffd8a0")][rng.randi() % 4].darkened(0.62), 2.0).tube(p + Vector3(-s * 0.1, 0, -1.0 + q * 0.66), 0.21, 0.21, 0.62, 1, 8)
							m.paint(Color("6c7a84"), 1.0).tube(p + Vector3(-s * 0.1, 0.36, -1.0 + q * 0.66), 0.23, 0.23, 0.10, 1, 8)
			m.paint(Color("5f7c8c"), 7.0).box(o + Vector3(0, 3.5, -30.6), Vector3(9.6, 7.4, 0.4))
			_suit(o + Vector3(0.7, 0, -14.0), 0.0)
			cam = Vector3(-0.6, 2.4, 1.6)
			to = Vector3(0.1, 2.9, -10.0)
			fov = 62.0
		12:                                            # the door of the Foundry
			m.paint(Color("2a3040"), 7.0).box(o + Vector3(0, 12, -34), Vector3(60, 24, 3))
			m.paint(Color("3a4256"), 7.0).plate(o + Vector3(0, 8, -32), Vector3(20, 16, 2), 0.5)
			m.paint(Color("141820"), 1.0).box(o + Vector3(0, 8, -30.9), Vector3(0.3, 16, 0.3))
			for s in [-1, 1]:
				m.paint(Color("38e0f0"), 2.0).box(o + Vector3(s * 10.8, 8, -30.9), Vector3(0.35, 16, 0.3))
				m.paint(Color("d99a12"), 1.0).box(o + Vector3(s * 5.0, 1.2, -30.85), Vector3(8.6, 0.7, 0.2))
			m.paint(Color("ff5a30"), 2.0).box(o + Vector3(0, 17.4, -30.6), Vector3(9.0, 0.7, 0.3))
			_suit(o + Vector3(1.6, 0, -11.0), 0.0)
			cam = Vector3(-0.8, 1.6, 2.0)
			to = Vector3(0.4, 6.2, -24.0)
			fov = 58.0
		13:                                            # the Bulwark
			_wreck("bulwark", o + Vector3(0.4, 0, -14.0), PI + 0.35)
			for i in 6:
				B.patch(m, o + Vector3(-6.0 + i * 2.3, 0, -8.2 + rng.randf_range(-1.5, 1.0)), 1.1, 4, 1.4, rng, dirt)
			cam = Vector3(-1.8, 2.8, 1.6)
			to = Vector3(0.4, 1.6, -13.0)
		14:                                            # the Foreman asks
			var f := _place("foreman", o + Vector3(5.6, 0, -21.0), PI + 0.25)
			f.sees = true
			_suit(o + Vector3(-1.9, 0, -8.4), -0.35, 0.9)
			B.patch(m, o + Vector3(-0.2, 0, -10.8), 1.2, 3, 1.7, rng, dirt)
			cam = Vector3(-3.0, 1.5, 1.2)
			to = Vector3(0.6, 5.0, -16.0)
			fov = 58.0
		15:                                            # Hall Zero
			var c := o + Vector3(0, 0, -20.0)
			_sky("5f9fd0", "f2cfa4", "ffe3b4", 0.0)
			m.paint(Color("33561f"), 11.0).tube(c - Vector3(0, 0.05, 0), 30.0, 30.0, 0.2, 1, 40)
			for i in 14:                               # ribs of the glass roof
				var a := TAU * i / 14.0
				var was := c + Vector3(cos(a), 0, sin(a)) * 27.0
				for k in range(1, 9):
					var q := k / 8.0 * PI * 0.5
					var p := c + Vector3(cos(a) * cos(q) * 27.0, sin(q) * 21.0, sin(a) * cos(q) * 27.0)
					m.at = Transform3D(Basis(Quaternion(Vector3.UP, (p - was).normalized())), (p + was) * 0.5)
					m.paint(Color("b8b4a4"), 1.0).box(Vector3.ZERO, Vector3(0.30, p.distance_to(was) + 0.1, 0.30))
					was = p
			m.at = Transform3D.IDENTITY
			for k in [0.18, 0.40, 0.62]:
				var q: float = k * PI * 0.5
				for i in 28:
					var a0 := TAU * i / 28.0
					var a1 := TAU * (i + 1) / 28.0
					var p0 := c + Vector3(cos(a0) * cos(q) * 27.0, sin(q) * 21.0, sin(a0) * cos(q) * 27.0)
					var p1 := c + Vector3(cos(a1) * cos(q) * 27.0, sin(q) * 21.0, sin(a1) * cos(q) * 27.0)
					m.at = Transform3D(Basis(Quaternion(Vector3.UP, (p1 - p0).normalized())), (p0 + p1) * 0.5)
					m.paint(Color("b8b4a4"), 1.0).box(Vector3.ZERO, Vector3(0.18, p0.distance_to(p1), 0.18))
			m.at = Transform3D.IDENTITY
			B.tree(m, c + Vector3(1.0, 0, -1.0), 15.0, rng, 420)
			for i in 60:
				var a := rng.randf() * TAU
				var d := rng.randf_range(3.0, 17.0)
				var p := c + Vector3(cos(a) * d, 0.05, sin(a) * d)
				if i % 3 == 0:
					B.flower(m, p, rng.randf_range(0.5, 1.2), rng)
				B.tuft(m, p + Vector3(0.5, 0, 0.2), rng.randf_range(0.5, 0.9), rng)
			_suit(c + Vector3(-5.2, 0, 7.0), -0.5, 0.1)
			cam = Vector3(-1.4, 2.0, 2.4)
			to = Vector3(0.4, 6.4, -20.0)
			fov = 60.0
	if not m.idx.is_empty():
		_stand(m)
	world.cam.position = o + cam
	world.cam.look_at(o + to)
	world.cam.fov = fov
	for i in 24:
		world.sync(0.05)
	if n == 7 or n == 9:
		for i in 10:
			world.sync(0.05)
	for id in world.robots:
		if world.robots[id].kind in ["ace", "claw", "smelter", "bulwark"]:
			world.robots[id].mat.set_shader_parameter("power", 0.0)
	await _shot("chapter")
	world.free_cam = false
	world.hands.visible = true

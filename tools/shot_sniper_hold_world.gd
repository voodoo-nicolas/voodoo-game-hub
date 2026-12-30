extends SceneTree

## The Hunt: pictures of the world alone (no menus, no sights).
##   python tools/solo_run.py "" res://tools/shot_sniper_hold_world.gd <folder> <region numbers, comma> <views, comma> [skin] [quality] [seed] --size 1280x720 --timeout 60 --renderer forward_plus
## An eighth word = a .pck to lay over the project first: the same pictures of an older build.
## views: start (from where you begin), high (over the map), near (next to the nearest animal), scope (that animal through the glass), film1 film2 film3 (a heart shot: flight, glass, show), speed (frames a second)

var E
var Data
var World
var out := ""
var regions: Array = []
var views: Array = []
var skin := "classic"
var q := 0
var sd := 1
var e
var world
var r := 0
var v := -1
var n := 0
var t0 := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	regions = Array(a[1].split(","))
	views = Array(a[2].split(","))
	skin = a[3] if a.size() > 3 else "classic"
	q = int(a[4]) if a.size() > 4 else 0
	sd = int(a[5]) if a.size() > 5 else 1
	if a.size() > 6:
		print("SHOT laid over: ", ProjectSettings.load_resource_pack(a[6], true))
	E = load("res://scripts/games/sniper_hold/sniper_hold_engine.gd")
	Data = load("res://scripts/games/sniper_hold/sniper_hold_data.gd")
	World = load("res://scripts/games/sniper_hold/sniper_hold_world.gd")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	world = World.new()
	root.add_child(world)
	_region()

func _region() -> void:
	v = -1
	r = int(regions.pop_front())
	e = E.new()
	t0 = Time.get_ticks_msec()
	e.begin(r, sd, ["r22", "r243", "r308", "r300", "r416"], "r308", {"tracker": 1}, {})
	var t1 := Time.get_ticks_msec()
	world.build(e, skin, q)
	while world.build_step():
		pass
	while world.has_method("ready_step") and not world.ready_step():
		await process_frame
	for i in 20:
		e.step(0.05)
	print("SHOT %s rules %d ms, picture %d ms, %d trees" % [Data.REGIONS[r].id, t1 - t0, Time.get_ticks_msec() - t1, e.land.trees.size()])
	v = -1
	_view()

func _aim(p: Vector3) -> void:
	var to: Vector3 = p - e.eye()
	e.yaw = atan2(-to.x, -to.z)
	e.pitch = asin(to.normalized().y)

func _view() -> void:
	v += 1
	n = 0
	if v >= views.size():
		return
	e.scoped = false
	if views[v] in ["near", "scope"] or views[v].begins_with("film"):
		var a: Dictionary = e.nearest_game()
		var gap := 9.0 if views[v] == "near" else 62.0
		var best := -1.0
		for k in 24:
			var an := k * TAU / 24.0
			var p: Vector3 = e.land.ground(a.pos.x + cos(an) * gap, a.pos.z + sin(an) * gap)
			var s: float = e.land.clear(p + Vector3(0, 1.6, 0), e.middle(a)) + 0.3 * absf(sin(wrapf(-an - a.yaw, -PI, PI))) - (5.0 if p.y < 0.0 else 0.0)
			if s > best:
				best = s
				e.pos = p
		_aim(e.middle(a))
		if views[v] != "near":
			e.scoped = true
			e.zoom = 5.0
		if views[v].begins_with("film"):
			a.rig.pose()
			var to: Vector3 = e.placed(a) * a.rig.organ_at("heart") - e.eye()
			var res: Dictionary = e.trace(e.eye(), (to.normalized() + Vector3(0, 0.002, 0)).normalized())
			print("SHOT %s hit %s %s" % [a.id, res.what, res.hit.get("organs", [])])
			if res.a != null:
				world.sync(0.016)
				world.film_start({"a": a, "b": res, "kill": true})
				world.film_step({"film1": 0.4, "film2": 1.1, "film3": 2.6}[views[v]])

func _process(dt: float) -> bool:
	n += 1
	if v < 0:
		return false
	if v >= views.size():
		if regions.is_empty():
			return true
		_region()
		return false
	if views[v] == "speed":
		e.move = Vector2(0, 1)
		for x in e.step(minf(dt, 0.1)):
			pass
		world.sync(minf(dt, 0.1))
		e.yaw += dt * 0.25
		if n == 10:
			t0 = Time.get_ticks_usec()
		if n == 90:
			print("SHOT speed %s q%d: %.1f ms a frame, %d draw calls, %d k triangles" % [Data.REGIONS[r].id, q, (Time.get_ticks_usec() - t0) / 80000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
			_view()
		return false
	if world.film.is_empty():
		world.sync(0.3)
	if views[v] == "high":
		world.cam.position = Vector3(-150, 95, 230)
		world.cam.look_at(Vector3(20, 0, -20))
		world.cam.fov = 60
	if n == 5:
		root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, Data.REGIONS[r].id, views[v]], 0.9)
		world.film_stop()
		_view()
	return false

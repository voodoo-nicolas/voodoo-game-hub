extends SceneTree

## Amazonia's 3D arena, one picture per view, always from the same seeds, so two runs can be laid side by side:
## the aim (sideways and upright), the rival's shore, the winner, the intro from above, in every mood + Skull mode.
## Only when named: face (her close up), arms (the three weapons), and the effects a moment after they start:
## splash, hit, head, stone, ground, flight (a throw on its way, seen by the chase camera).
## Prints a LOOK line per mood: draw calls, triangles and GPU / CPU milliseconds of the 3D view.
##   godot --path . --script res://tools/look_aa.gd -- <out_dir> [styles, e.g. 0,1,2,3] [views, e.g. aim,rival]
## Style 3 = Skull mode. Run it through tools/look_aa.py (hidden desktop, throwaway user:// folder).

const SEEDS := [4242, 31, 777, 4242]
var out_dir := ""
var game: Control
var views: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var styles: PackedStringArray = (args[1] if args.size() > 1 else "0,1,2,3").split(",")
	if args.size() > 2:
		views = Array(args[2].split(","))
	_run(styles)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _shot(name: String) -> void:
	await _wait(2)
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.92)
	print("SHOT ", name)

func _want(v: String) -> bool:
	return views.is_empty() or v in views

## The camera held still at a spot of our own.
func _hold(pos: Vector3, look: Vector3, fov: float) -> void:
	var c: Camera3D = game.world.cam
	c.position = pos
	c.look_at(look, Vector3.UP)
	c.fov = fov

## What each part costs: best frames with it switched off against best frames of the whole picture,
## taken in turns, because this PC's clock moves up and down by half while it runs.
func _best(vp: RID, frames: int) -> float:
	await _wait(3)
	var best := 9999.0
	for n in frames:
		await process_frame
		best = minf(best, RenderingServer.viewport_get_measured_render_time_gpu(vp))
	return best

func _cost(vp: RID, what: String, off: Callable, on: Callable) -> void:
	var a := 9999.0
	var b := 9999.0
	for k in 3:
		a = minf(a, await _best(vp, 5))
		off.call()
		b = minf(b, await _best(vp, 5))
		on.call()
	print("LOOK   without %-10s %.1f -> %.1f ms" % [what, a, b])

func _bench(vp: RID) -> void:
	var w = game.world
	var v: SubViewport = game.view3d
	var water: Node3D = null
	for c in w.get_children():
		if c is MeshInstance3D and c.material_override == w.water_mat:
			water = c
	await _cost(vp, "shore", w.scenery.hide, w.scenery.show)
	await _cost(vp, "crags", w.level.hide, w.level.show)
	await _cost(vp, "water", water.hide, water.show)
	await _cost(vp, "shadows", w.sun.set_shadow.bind(false), w.sun.set_shadow.bind(true))
	await _cost(vp, "glow", w.env.set_glow_enabled.bind(false), w.env.set_glow_enabled.bind(true))
	await _cost(vp, "MSAA", v.set_msaa_3d.bind(Viewport.MSAA_DISABLED), v.set_msaa_3d.bind(Viewport.MSAA_2X))
	await _cost(vp, "30 % px", v.set_scaling_3d_scale.bind(0.7), v.set_scaling_3d_scale.bind(1.0))

func _run(styles: PackedStringArray) -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this user:// folder is signed in; run it through tools/look_aa.py")
		quit(1)
		return
	await _wait(3)
	change_scene_to_file("res://scenes/games/ancient_assassins/ancient_assassins.tscn")
	print("LOOK renderer ", RenderingServer.get_current_rendering_method())
	await _wait(20)
	game = current_scene
	if game == null or not game.has_method("_new_vs_cpu"):   # a script error: leave at once, others wait for the lock
		print("LOOK error: the game did not load")
		quit(1)
		return
	game.home.play_now(game._new_vs_cpu.bind(1))
	while not game.started:   # the arena is made behind the menu (aa_world.gd "loading")
		await process_frame
	await _wait(5)
	game.world.skip_intro()
	await _wait(3)
	var vp: RID = game.view3d.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for s in styles:
		var st := int(s)
		var w = game.world
		w.skull = st == 3
		game.engine.reset(SEEDS[st], {"chars": [0, 1], "style": st % 3, "dist": 25.0})
		var t0 := Time.get_ticks_msec()
		game._reset_fx()
		print("LOOK a fight in a new mood built in %d ms" % (Time.get_ticks_msec() - t0))
		t0 = Time.get_ticks_msec()
		game._reset_fx()
		print("LOOK the next fight in the same mood in %d ms" % (Time.get_ticks_msec() - t0))
		game._start_turn()
		game.world.snap_camera(0)
		game.world.aim_wide = 1.0
		game.banner_t = 0.0
		var tag := "s%d_" % st
		await _wait(25)
		if _want("aim"):
			await _shot(tag + "aim")
		var gpu := 9999.0
		var cpu := 0.0
		for n in 20:
			await process_frame
			gpu = minf(gpu, RenderingServer.viewport_get_measured_render_time_gpu(vp))
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		print("LOOK style %d: %d draw calls, %d k triangles, GPU best %.1f ms, CPU %.1f ms" % [st,
			game.view3d.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			game.view3d.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
			gpu, cpu / 20.0])
		if "bench" in views:
			await _bench(vp)
		if _want("tall"):
			root.size = Vector2i(405, 720)
			await _wait(8)
			await _shot(tag + "tall")
			root.size = Vector2i(1280, 720)
			await _wait(8)
		# Our own camera from here: the game stands still.
		game.set_process(false)
		var e = game.engine
		var rv: Vector3 = e.feet(1)
		var rf: Vector3 = e.forward(1)
		var side: Vector3 = rf.cross(Vector3.UP)
		if _want("rival"):
			_hold(rv + rf * 8.0 + Vector3(0, 1.6, 0) + side * 2.0, rv + Vector3(0, 0.6, 0), 60.0)
			await _shot(tag + "rival")
		var me: Vector3 = e.feet(0)
		var mf: Vector3 = e.forward(0)
		if _want("winner"):
			_hold(me + mf * 4.2 + Vector3(0, 1.45, 0) + side * 0.9, me + Vector3(0, 1.1, 0), 58.0)
			await _shot(tag + "winner")
		if _want("above"):
			_hold(me - mf * 9.0 + Vector3(0, 9.0, 0) - side * 6.0, me.lerp(rv, 0.45), 62.0)
			await _shot(tag + "above")
		await _closeups(tag, me, mf, rv, rf, side)
		game.set_process(true)
	quit()

func _closeups(tag: String, me: Vector3, mf: Vector3, rv: Vector3, rf: Vector3, side: Vector3) -> void:
	var w = game.world
	var named: Array = views.filter(func(v: String) -> bool: return v in ["face", "arms", "splash", "hit", "head", "stone", "ground", "flight"])
	if named.is_empty():
		return
	game.hud.visible = false
	var ms := mf.cross(Vector3.UP)
	if "face" in named:
		_hold(me + mf * 1.7 + Vector3(0, 1.5, 0) + ms * 0.5, me + Vector3(0, 1.32, 0), 50.0)
		await _shot(tag + "face")
	if "arms" in named:
		var at := me + mf * 1.2 + Vector3(0, 2.0, 0)
		var shown: Array = []
		for k in 3:
			var n: Node3D = w.weapon_mesh(k)
			w.add_child(n)
			n.position = at + ms * (k - 1.0) * 0.62
			n.rotation = Vector3(0.35, atan2(-ms.x, -ms.z) + 0.25, 0) if k == 0 else Vector3(0.15, atan2(mf.x, mf.z) + PI / 2.0 + 0.4, 0.0) if k == 1 else Vector3(PI / 2.0 - 0.45, atan2(mf.x, mf.z), 0)
			shown.append(n)
		_hold(at + mf * 1.7 + Vector3(0, 0.1, 0), at, 62.0)
		await _shot(tag + "arms")
		for n in shown:
			n.queue_free()
	for f in [["splash", "water", 0.28], ["hit", "hit", 0.09], ["head", "hit_head", 0.12], ["stone", "stone", 0.12], ["ground", "ground", 0.3]]:
		if not f[0] in named:
			continue
		var p: Vector3 = rv + Vector3(0, 1.2, 0)
		if f[1] == "water":
			p = Vector3(rv.x, 0, rv.z) + rf * 7.0 + side * 2.0
		elif f[1] == "ground":
			p = rv + rf * 1.0 + side * 0.8
		elif f[1] == "stone":
			p = rv + rf * 3.6 - Vector3(0, 0.7, 0)
		_hold(p + rf * 5.0 + Vector3(0, 1.3, 0) + side * 1.2, p + Vector3(0, 0.3, 0), 60.0)
		await _wait(2)
		w.burst(p, f[1])
		await create_timer(f[2]).timeout
		root.get_texture().get_image().save_jpg(out_dir.path_join(tag + f[0] + ".jpg"), 0.92)
		await create_timer(1.2).timeout
	if "flight" in named:
		game.hud.visible = true
		game.set_process(true)
		game.engine.set_aim(0, 0.0, 16.0)
		game._throw()
		await create_timer(1.5).timeout
		await _shot(tag + "flight")
	game.hud.visible = true

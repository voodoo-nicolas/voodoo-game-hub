extends SceneTree

## Amazonia's 3D arena, one picture per view, always from the same seeds, so two runs can be laid side by side:
## the aim (sideways and upright), the rival's shore, the winner, the intro from above, in every mood + Skull mode.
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
	game.home.play_now(game._new_vs_cpu.bind(1))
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
		game.set_process(true)
	quit()

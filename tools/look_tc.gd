extends SceneTree

## Tank Clash's 3D valley, one picture per view, always from the same seeds, so two runs can be laid side by side.
## Views: aim, tall (upright phone), mine (your tank from the front), rival (the enemy's hill), above, winner,
## flash (the gun fires), flight (the shell on its way), boom1 / boom2 / boom3 (a burst after 0.1 / 0.5 / 1.6 s),
## and only when named: paints (every Shop paint), hurt (a badly hit tank), wreck, bench (what each part costs).
## Prints a LOOK line per mood: draw calls, triangles, GPU / CPU milliseconds of the 3D view, time to build a fight.
##   godot --path . --script res://tools/look_tc.gd -- <out_dir> [styles, e.g. 0,1,2,3] [views, e.g. aim,rival]
## Style 3 = Skull mode. Run it through tools/look_tc.py (hidden desktop, throwaway user:// folder).

const SEEDS := [4242, 31, 777, 4242]
const ONLY_NAMED := ["paints", "hurt", "wreck", "bench"]
var out_dir := ""
var game: Control
var views: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	if args.size() > 2:
		views = Array(args[2].split(","))
	_run((args[1] if args.size() > 1 else "0,1,2,3").split(","))

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _shot(name: String) -> void:
	await _wait(2)
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.92)
	print("SHOT ", name)

func _want(v: String) -> bool:
	return v in views or (views.is_empty() and not v in ONLY_NAMED)

func _hold(pos: Vector3, look: Vector3, fov: float) -> void:
	var c: Camera3D = game.world.cam
	c.position = pos
	c.look_at(look, Vector3.UP)
	c.fov = fov

## Runs the world for `secs` of game time with the camera where we put it.
func _play(secs: float, pos: Vector3, look: Vector3, fov: float) -> void:
	var t0 := Time.get_ticks_usec()
	var last := t0
	var times: Array = []
	while (Time.get_ticks_usec() - t0) / 1e6 < secs:
		await process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(game.view3d.get_viewport_rid()))
		var now := Time.get_ticks_usec()
		game.world.tick((now - last) / 1e6, {"view": 0, "aiming": -1, "chase": false, "winner": -1, "guide": false})
		last = now
		_hold(pos, look, fov)
	times.sort()
	print("LOOK   frame %.1f ms (middle one of %d; slowest %.1f)" % [times[times.size() / 2], times.size(), times[-1]])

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
	for k in 2:
		a = minf(a, await _best(vp, 3))
		off.call()
		b = minf(b, await _best(vp, 3))
		on.call()
	print("LOOK   without %-10s %.1f -> %.1f ms" % [what, a, b])

func _bench(vp: RID) -> void:
	var w = game.world
	var v: SubViewport = game.view3d
	var parts := {}
	for n in w.level.get_children():
		if n.has_meta("part"):
			parts[n.get_meta("part")] = parts.get(n.get_meta("part"), []) + [n]
	for k in parts:
		var set_all := func(on: bool) -> void:
			for n in parts[k]:
				n.visible = on
		await _cost(vp, str(k), set_all.bind(false), set_all.bind(true))
	await _cost(vp, "tanks", w.tanks3d.hide, w.tanks3d.show)
	if w.sun.shadow_enabled:
		await _cost(vp, "shadows", w.sun.set_shadow.bind(false), w.sun.set_shadow.bind(true))
	if w.env.glow_enabled:
		await _cost(vp, "glow", w.env.set_glow_enabled.bind(false), w.env.set_glow_enabled.bind(true))
	await _cost(vp, "MSAA", v.set_msaa_3d.bind(Viewport.MSAA_DISABLED), v.set_msaa_3d.bind(v.msaa_3d))
	await _cost(vp, "30 % px", v.set_scaling_3d_scale.bind(v.scaling_3d_scale * 0.7), v.set_scaling_3d_scale.bind(v.scaling_3d_scale))

func _run(styles: PackedStringArray) -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this user:// folder is signed in; run it through tools/look_tc.py")
		quit(1)
		return
	for f in DirAccess.get_files_at("res://scripts/games/tank_clash"):      # a script error: leave at once
		if f.ends_with(".gd") and not (load("res://scripts/games/tank_clash/" + f) as GDScript).can_instantiate():
			print("LOOK error: %s does not compile" % f)
			quit(1)
			return
	await _wait(3)
	var t_open := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/games/tank_clash/tank_clash.tscn")
	await _wait(3)
	print("LOOK renderer %s, game opened in %d ms" % [RenderingServer.get_current_rendering_method(), Time.get_ticks_msec() - t_open])
	await _wait(17)
	game = current_scene
	if game == null or not game.has_method("_new_fight") or game.world == null or game.world.level == null:
		print("LOOK error: the game did not load")
		quit(1)
		return
	if game.info and game.info.has_method("close"):
		game.info.close()
	game.home.hide_home()
	game.mode = "cpu"
	var vp: RID = game.view3d.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for s in styles:
		var st := int(s)
		var w = game.world
		var e = game.engine
		w.voodoo = st == 3
		game._new_fight({"style": st % 3})
		var opts := {"style": st % 3, "dist": 104.0, "graffiti": [1, 3], "flag": [1, 6], "paint": [[0, 6, 2, 0][st], [1, 4, 8, 1][st]]}
		e.reset(SEEDS[st], opts)
		var t0 := Time.get_ticks_msec()
		w.rebuild()
		print("LOOK a new valley built in %d ms" % (Time.get_ticks_msec() - t0))
		w.snap_camera(0)
		e.set_aim(0, 6.0, 14.0)
		game._begin_turn()
		game.banner_t = 0.0
		var tag := "s%d_" % st
		await _wait(30)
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
		game.set_process(false)   # our own camera from here
		game.hud.visible = false
		for n in game.get_children():
			if n is MarginContainer or n is Button:
				n.set_meta("was", n.visible)
				n.visible = false
		var me: Vector3 = e.base(0)
		var mf: Vector3 = e.forward(0)
		var mr: Vector3 = mf.cross(Vector3.UP)
		var ev: Vector3 = e.base(1)
		var ef: Vector3 = e.forward(1)
		var er: Vector3 = ef.cross(Vector3.UP)
		w.guide_mesh.clear_surfaces()
		w.ring_mesh.clear_surfaces()
		if _want("mine"):
			_hold(me + mf * 5.4 + mr * 3.4 + Vector3(0, 1.9, 0), me + Vector3(0, 1.0, 0), 58.0)
			await _shot(tag + "mine")
		if _want("rival"):
			_hold(ev + ef * 11.0 + er * 4.0 + Vector3(0, 2.6, 0), ev + Vector3(0, 1.0, 0), 58.0)
			await _shot(tag + "rival")
		if _want("winner"):
			_hold(me + mr * -7.5 - mf * 4.0 + Vector3(0, 3.6, 0), me + Vector3(0, 1.0, 0) + mf * 3.0, 58.0)
			await _shot(tag + "winner")
		if _want("above"):
			_hold(me - mf * 26.0 + Vector3(0, 26, 0), me + mf * 34.0, 58.0)
			await _shot(tag + "above")
		if _want("paints"):
			for k in range(0, w.PAINTS.size(), 2):
				e.tanks[0].paint = k
				e.tanks[1].paint = k + 1
				w.rebuild()
				await _play(0.1, me + mf * 5.4 + mr * 3.4 + Vector3(0, 1.9, 0), me + Vector3(0, 1.0, 0), 58.0)
				await _shot(tag + "paint%d" % k)
				await _play(0.1, ev + ef * 5.4 + er * 3.4 + Vector3(0, 1.9, 0), ev + Vector3(0, 1.0, 0), 58.0)
				await _shot(tag + "paint%d" % (k + 1))
			e.tanks[0].paint = opts.paint[0]
			e.tanks[1].paint = opts.paint[1]
			w.rebuild()
		if _want("hurt"):
			e.tanks[0].hp = 20
			var hp := me + mf * 6.4 + mr * 4.4 + Vector3(0, 2.4, 0)
			await _play(2.5, hp, me + Vector3(0, 1.4, 0), 58.0)
			await _shot(tag + "hurt")
			e.tanks[0].hp = int(e.tanks[0].max)
		if _want("flash"):
			w.fire_fx(0)
			var fp := me + mf * 2.0 + mr * 8.0 + Vector3(0, 2.6, 0)
			await _play(0.01, fp, me + mf * 2.0 + Vector3(0, 1.4, 0), 58.0)
			await _shot(tag + "flash")
		if _want("flight"):
			e.fire()
			var n := 0
			while not e.shot.is_empty() and e.shot.age < 1.3 and n < 400:
				n += 1
				await process_frame
				e.step(1.0 / 60.0)
				w.tick(1.0 / 60.0, {"view": 0, "aiming": -1, "chase": true, "winner": -1, "guide": false})
			await _shot(tag + "flight")
			e.shot = {}
		var at := me + mf * 22.0 + mr * 3.0
		at.y = e.ground_h(at.x, at.z)
		for k in 3:
			if _want("boom%d" % (k + 1)):
				var bp := at + mr * (k - 1) * 11.0
				bp.y = e.ground_h(bp.x, bp.z)
				w.burst(bp, true)
				await _play([0.1, 0.5, 1.6][k], bp - mf * 13.0 + Vector3(0, 3.4, 0), bp + Vector3(0, 2.0, 0), 58.0)
				await _shot(tag + "boom%d" % (k + 1))
		if _want("wreck"):
			e.tanks[1].hp = 0
			w.burst(ev + Vector3(0, 1.0, 0), true)
			await _play(2.6, ev + ef * 9.0 + er * 5.0 + Vector3(0, 3.0, 0), ev + Vector3(0, 1.2, 0), 58.0)
			await _shot(tag + "wreck")
			e.tanks[1].hp = int(e.tanks[1].max)
		if _want("boom1") or _want("wreck"):       # is anything left behind that costs time?
			w.fx.clear()
			w.rebuild()
			await _wait(5)
			_hold(me + mf * 5.4 + mr * 3.4 + Vector3(0, 1.9, 0), me + Vector3(0, 1.0, 0), 58.0)
			print("LOOK   after the bursts, all cleared: %.1f ms, %d effect nodes" % [await _best(vp, 12), w.fx.get_child_count()])
		w.cam.fov = 58.0
		game.hud.visible = true
		for n in game.get_children():
			if n.has_meta("was"):
				n.visible = n.get_meta("was")
		game.set_process(true)
	print("LOOK done")
	quit(0)

extends SceneTree
## Pictures and frame times of Ball Run's 3D view on its own (no menus). Run through tools/look_ball_run.py.
##   args: <out_dir> <spots e.g. z0,z2,loop,saw> <pic | bench> [skull]
## p<n> = the portal into level kind n; z<n> = level kind n (0-15, engine.ZONES) a little way in; a piece name (loop, helix, gap, jump...) = that piece just ahead;
## an object name (block, saw, laser, boost, slow, shield, magnet, orb, gate, cp, gem) = the first one ahead.

const BrEngine = preload("res://scripts/games/ball_run/ball_run_engine.gd")
const WORLD := "res://scripts/games/ball_run/ball_run_world.gd"
const PIECES := ["loop", "loop2", "twist", "twist2", "cork", "helix", "bend", "sbend", "gap", "jump", "hill", "curve"]
const DT := 1.0 / 60.0

var out := ""
var e
var w
var vp: SubViewport

func _initialize() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: real user folder")
		quit(1)
		return
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

## Rolls the ball on by `secs` of game time (it jumps gaps by itself: god mode).
func _roll(secs: float, drawn := false) -> void:
	for i in int(secs / DT):
		e.step(DT)
		w.tick(DT)
		if drawn and i % 6 == 0:
			await process_frame

func _go(from: float, sd: int) -> void:
	seed(7)
	e.god = true
	e.reset(sd, 1, from)
	e.base_speed = e.speed_at(from)
	e.speed = e.base_speed
	w.rng.seed = 4242
	w.reset_road()

func _spot(v: String) -> void:
	if v.begins_with("z"):
		var at := v.substr(1).split("_")   # z3_200 = level kind 3, from 200 m into it; z3_200_14 = the same on road number 14
		_go(int(at[0]) * 500.0 + (float(at[1]) if at.size() > 1 else 60.0), int(at[2]) if at.size() > 2 else 11)
		await _roll(3.0, true)
		return
	if v.begins_with("p") and v.substr(1).is_valid_int():
		var gate := int(v.substr(1)) * 500.0
		_go(gate - 60.0, 11)
		while e.dist < gate - 9.0:
			await _roll(DT * 6.0, true)
		return
	if v.begins_with("a") and v.substr(1).is_valid_int():   # a<n> = a gate of rock ahead in level kind n
		for sd in range(11, 25):
			_go(int(v.substr(1)) * 500.0 + 60.0, sd)
			await _roll(0.1)
			var gate_at := 1.0e9
			for x in w.places.arch_at:
				if x > e.s + 34.0:
					gate_at = minf(gate_at, x)
			if gate_at > e.s + 260.0:
				continue
			while e.s < gate_at - 34.0:
				await _roll(DT * 6.0, true)
			return
		print("LOOK no gate of rock in ", v)
		return
	if v in PIECES:
		_go(1120.0, 11)
		await _roll(1.0, true)
		seed(7)
		e.dev_piece(v)
		w.reset_road()
		await _roll(0.9 if v != "helix" else 1.6, true)
		return
	# An object: the first of its kind on the road, seen from 14 m before it.
	for z in [2, 6, 10, 12, 13, 4, 14]:
		for sd in [11, 12, 13]:
			_go(z * 500.0 + 60.0, sd)
			for o in e.objects:
				if str(o.k) == v and float(o.s) > e.s + 20.0:
					for g in 900:
						if e.s >= float(o.s) - 11.0:
							break
						e.step(DT)
						w.tick(DT)
						if g % 6 == 0:
							await process_frame
					return
	print("LOOK no ", v, " found")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	print("LOOK gpu ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_current_rendering_method())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(2)
	var box := SubViewportContainer.new()
	box.stretch = true
	root.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	box.add_child(vp)
	e = BrEngine.new()
	e.reset(11)
	# world=<res path>: another version of the view, to compare (a copy of an older ball_run_world.gd).
	var path := WORLD
	for a in args:
		if a.begins_with("world="):
			path = a.substr(6)
	w = load(path).new()
	vp.add_child(w)
	w.setup(e)
	if w.has_method("fit_view"):
		w.fit_view(vp, root.size)
	w.set_ball(Color("0a5cff"), Color("7ff0ff"), false)
	if "skull" in args:
		w.set_skin(true)
	if "glow" in args:   # the look of stronger graphics chips
		w.env.glow_enabled = true
	for v in args[1].split(","):
		await _spot(v)
		await _wait(3)
		if args[2] == "bench":
			var n := 0
			var worst := 0
			var t := Time.get_ticks_usec()
			var last := t
			while Time.get_ticks_usec() - t < 3000000:
				e.step(DT)
				w.tick(DT)
				await process_frame
				var now := Time.get_ticks_usec()
				worst = maxi(worst, now - last)
				last = now
				n += 1
			print("LOOK %s: %.1f ms a frame, worst %.0f ms, %d draw calls, %dk triangles" % [v, (Time.get_ticks_usec() - t) / 1000.0 / n, worst / 1000.0,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
			continue
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join(v + ".jpg"), 0.92)
	quit()

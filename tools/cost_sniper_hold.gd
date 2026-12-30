extends SceneTree

## The Hunt: what each part of the picture costs the graphics chip, and which step of the loading is slow.
## A last word "quick" = only the whole picture (to compare two builds back to back).
##   python tools/solo_run.py "" res://tools/cost_sniper_hold.gd <folder, unused> <regions, comma> [older build .pck] --size 1280x720 --timeout 75 --renderer forward_plus
## Prints the middle value of the measured times (they hold up better on a busy PC than frames a second).

const DIR := "res://scripts/games/sniper_hold/sniper_hold_"
var world
var e
var _far: Array = []
var _air: Array = []

func _initialize() -> void:
	_run()

## Middle value of the chip's time over a few frames.
func _gpu(frames: int) -> float:
	var g: Array = []
	for i in frames + 3:
		await process_frame
		world.sync(0.0)
		if i >= 3:
			g.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	g.sort()
	return g[g.size() / 2]

func _of(shader_word: String) -> Array:
	return world.stage.find_children("*", "GeometryInstance3D", true, false).filter(func(m): return m.visible and m.material_override is ShaderMaterial and shader_word in m.material_override.shader.code)

func _kind(m: MultiMeshInstance3D) -> String:
	if m.multimesh.mesh == world._tuft:
		return "tuft"
	if m.visibility_range_begin > 0.0:
		return "far"
	return "near" if m.visibility_range_end < 80.0 else "bush"

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	if a.size() > 2 and a[2].ends_with(".pck"):
		print("SHOT COST laid over: ", ProjectSettings.load_resource_pack(a[2], true))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	world = load(DIR + "world.gd").new()
	root.add_child(world)
	var data = load(DIR + "data.gd")
	for r in a[1].split(","):
		e = load(DIR + "engine.gd").new()
		e.begin(int(r), 1, ["r22", "r308"], "r308", {"tracker": 1}, {})
		var t := Time.get_ticks_usec()
		world.build(e, "classic", 0)
		var steps: Array = [["build", (Time.get_ticks_usec() - t) / 1000]]
		var more := true
		while more:
			t = Time.get_ticks_usec()
			var job: String = str(world._jobs[0].get_method()) if not world._jobs.is_empty() else "-"
			more = world.build_step()
			steps.append([job, (Time.get_ticks_usec() - t) / 1000])
		t = Time.get_ticks_msec()
		while world.has_method("ready_step") and not world.ready_step():
			await process_frame
		steps.append(["shade", Time.get_ticks_msec() - t])
		for i in 3:
			t = Time.get_ticks_msec()
			world.sync(0.02)
			await process_frame
			steps.append(["frame%d" % i, Time.get_ticks_msec() - t])
		steps.sort_custom(func(x, y): return x[1] > y[1])
		print("SHOT COST %s slowest steps (ms): %s" % [data.REGIONS[int(r)].id, steps.slice(0, 7)])
		var alls: Array = []
		if a[-1] == "quick":                          # only what the whole picture costs: 60 views round you
			for turn in 60:
				e.yaw = turn * TAU / 12.0
				alls.append(await _gpu(5))
		for part in [] if a[-1] == "quick" else [["sky", ["uniform float stars"]], ["ground", ["leaf_floor"]], ["plants", ["uniform sampler2D leaves"]], ["  tufts", ["uniform sampler2D leaves"], "tuft"], ["  near trees", ["uniform sampler2D leaves"], "near"], ["  far trees", ["uniform sampler2D leaves"], "far"], ["  bushes", ["uniform sampler2D leaves"], "bush"]]:
			var hid: Array = []
			for w in part[1]:
				hid.append_array(_of(w) if part.size() < 3 else _of(w).filter(func(m): return m is MultiMeshInstance3D and _kind(m) == part[2]))
			var d: Array = []
			for turn in 5:                     # with and without in quick turns: other programs use the chip too
				var full: float = await _gpu(5)
				for m in hid:
					m.layers = 0
				d.append(full - await _gpu(5))
				alls.append(full)
				for m in hid:
					m.layers = 1
			d.sort()
			print("SHOT COST   %-14s costs %5.1f ms   (%.1f to %.1f)" % [part[0], d[2], d[1], d[3]])
		if a.size() > 2 and a[-1] == "rest":          # the costs that belong to no single part
			var env: Environment = world.env
			var beasts: Array = world.beasts.values()
			var tests := [["colour correction", func(on): env.adjustment_enabled = on], ["fog", func(on): env.fog_enabled = on], ["sun in the fog", func(on): env.fog_sun_scatter = 0.12 if on else 0.0],
				["animals", func(on): for b in beasts: b.visible = on], ["glow", func(on): env.glow_enabled = on and false], ["mountains", func(on): for m in _of("snow_from = 9.0") + _far: m.visible = on],
				["air, birds", func(on): for m in _air: m.visible = on]]
			_far = _of("snow_from = 9.0")
			_air = _of("narrow") + _of("beat")
			for x in tests:
				var d: Array = []
				for turn in 5:
					var full: float = await _gpu(5)
					x[1].call(false)
					d.append(full - await _gpu(5))
					x[1].call(true)
				d.sort()
				print("SHOT COST   %-18s costs %5.1f ms   (%.1f to %.1f)" % [x[0], d[2], d[1], d[3]])
		alls.sort()
		print("SHOT COST   everything           %5.1f ms   (best %.1f)" % [alls[alls.size() / 2], alls[0]])
	quit()

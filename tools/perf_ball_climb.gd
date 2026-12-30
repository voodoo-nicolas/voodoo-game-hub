extends SceneTree
## Ball Climb: what a frame costs, part by part (each part switched off in turn, three rounds, medians).
##   python tools/solo_run.py "" res://tools/perf_ball_climb.gd <out_dir> [level] --size 540x1170 ; read godot.log
func _t(n: int) -> float:
	var a: Array = []
	for i in 3:
		await process_frame
	for i in n:
		var t0 := Time.get_ticks_usec()
		await process_frame
		a.append((Time.get_ticks_usec() - t0) / 1000.0)
	a.sort()
	return a[n / 2]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	change_scene_to_file("res://scenes/games/bouncy_ball/bouncy_ball.tscn")
	for i in 15:
		await process_frame
	var g = current_scene
	g.world.auto_quality = false
	print("SHOT gpu ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_current_rendering_method())
	for lv in Array((a[1] if a.size() > 1 else "82").split(",")):
		g.mode = "reloaded"
		g.play_level = int(lv)
		g._new_game()
		g.home.visible = false
		paused = false
		g._dev_top()
		var w = g.world
		var vp: SubViewport = w.get_viewport()
		var parts := {
			"all": [func(): pass, func(): pass],
			"nothing": [func(): g.view_box.visible = false, func(): g.view_box.visible = true],
			"no wall": [func(): w.level_root.visible = false, func(): w.level_root.visible = true],
			"no shadows": [func(): w.light.shadow_enabled = false, func(): w.light.shadow_enabled = true],
			"no scenery": [func(): w.scenery.stuff.visible = false, func(): w.scenery.stuff.visible = true],
			"no ground": [func(): w.scenery.ground.visible = false, func(): w.scenery.ground.visible = true],
			"no weather": [func(): w.scenery.air.visible = false, func(): w.scenery.air.visible = true],
			"no msaa": [func(): vp.msaa_3d = Viewport.MSAA_DISABLED, func(): vp.msaa_3d = Viewport.MSAA_2X],
			"no glow": [func(): w.env.glow_enabled = false, func(): w.env.glow_enabled = true],
			"plain sky": [func(): w.env.background_mode = Environment.BG_COLOR, func(): w.env.background_mode = Environment.BG_SKY],
			"half size": [func(): vp.scaling_3d_scale = 0.5, func(): vp.scaling_3d_scale = 1.0],
		}
		var got := {}
		for round_ in 3:
			for k in parts:
				parts[k][0].call()
				got[k] = got.get(k, []) + [await _t(9)]
				parts[k][1].call()
		for k in parts:
			got[k].sort()
			print("SHOT L%s %s: %.1f ms  (%s)" % [lv, k, got[k][1], got[k]])
	quit()

extends SceneTree

## Records what a race of Road Rage sounds like, without a speaker: the grid, the start and 14 seconds of
## racing (the computer drives), then a bubble wearing off, a spin and a time off the road.
##   godot --headless --path . --script res://tools/rec_road_rage.gd -- <out.wav>
## Run it with APPDATA on an empty folder.

func _initialize() -> void:
	_run(OS.get_cmdline_user_args()[0])

func _run(out: String) -> void:
	for i in 4:
		await process_frame
	change_scene_to_file("res://scenes/games/road_rage/road_rage.tscn")
	var game = null
	while game == null:
		await process_frame
		if current_scene != null and current_scene.has_method("review_track") and current_scene.home != null:
			game = current_scene
		elif Engine.get_process_frames() % 90 == 89:
			change_scene_to_file("res://scenes/games/road_rage/road_rage.tscn")
	game.home.hide_home()
	var rec := AudioEffectRecord.new()
	var bus := AudioServer.get_bus_index("SFX")
	AudioServer.add_bus_effect(bus, rec)
	rec.set_recording_active(true)
	game._begin("race", 0)
	game.prefs.auto_gas = true
	var marks: Array = []
	var t0 := Time.get_ticks_msec()
	var auto := false
	var did := {}
	while Time.get_ticks_msec() - t0 < 24000:
		await process_frame
		var s := (Time.get_ticks_msec() - t0) / 1000.0
		var k = game.engine.kart(0)
		if game.engine.t >= 0.0 and not auto:
			auto = true
			marks.append(["go", s])
			game.review_auto()
		if s > 14.0 and not did.has("shield"):
			did["shield"] = true
			marks.append(["bubble ends in 2 s", s])
			k.shield_t = 2.0
		if s > 17.5 and not did.has("spin"):
			did["spin"] = true
			marks.append(["spin", s])
			k.shield_t = 0.0
			k.safe_t = 0.0
			game.engine.hit(k, "spin", 1)
		if int(s * 2.0) != int(did.get("log", -1)):
			did["log"] = int(s * 2.0)
			var v = game.audio.voices[0]
			var on: Array = []
			for n in v.gains:
				if v.gains[n] > 0.03:
					on.append("%s %.2f" % [n, v.gains[n]])
			var near := 0
			for rv in game.audio.rivals:
				near += int(rv.motor.playing)
			print("REC %5.1f s  speed %.2f  gear %d  rpm %.2f  rivals heard %d  %s" % [s, k.f / k.top, v.revs.gear, v.revs.rpm, near, ", ".join(on)])
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav(out)
	print("REC marks ", marks)
	quit(0)

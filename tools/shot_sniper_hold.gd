extends SceneTree

## The Hunt (sniper_hold) in a real window: the game itself, menus and play.
##   python tools/solo_run.py "" res://tools/shot_sniper_hold.gd <folder> <steps, comma> --size 1280x720 --timeout 60 --renderer forward_plus
## Steps: a menu name (landing region shop gear guide inside records options), hunt0..hunt6 (starts a hunt there and waits
## for the picture), walk, scope, shot (a shot and its film: 3 pictures), flash (from the hip: flash, then smoke), sun (looks into it),
## miss (into the ground 9 m off), close (3 m from an animal), pause, end, speed, rich (points to spend),
## a .pck file as the first step = the same pictures of that older build. voodoo / classic, es, big (text 1.4), pad (show the touch buttons).

var out := ""
var steps: Array = []
var game

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	steps = Array(a[1].split(","))
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name_: String) -> void:
	await _wait(3)
	root.get_texture().get_image().save_png(out.path_join(name_ + ".png"))
	print("SHOT ", name_)

func _until(test: Callable, secs: float) -> void:
	var t := Time.get_ticks_msec()
	while not test.call() and Time.get_ticks_msec() - t < secs * 1000.0:
		await process_frame

func _run() -> void:
	await _wait(3)
	if steps[0].ends_with(".pck"):                # an older build laid over the project, to compare with
		print("SHOT laid over: ", ProjectSettings.load_resource_pack(steps.pop_front(), true))
	change_scene_to_file("res://scenes/games/sniper_hold/sniper_hold.tscn")
	await _wait(12)
	game = current_scene
	game.progress.mem_only = true
	var st = root.get_node_or_null("Settings")
	var no := 0
	for s in steps:
		no += 1
		var nm := "%02d_%s" % [no, s]
		match s:
			"rich":
				game.progress.data.earned = 4000
				game.progress.data.paid = {"rg:europe": 600, "rf:r243": 150}
				game.home.refresh()
			"es":
				TranslationServer.set_locale("es")
				game.home.refresh()
			"big":
				st.set_text_size(2)
				await _wait(10)
			"voodoo", "classic":
				game._set_skin(s)
			"landing":
				await _shot(nm)
			"region", "shop", "guide", "records", "options":
				game.home.go_screen(s)
				await _wait(40)
				await _shot(nm)
			"gear", "inside", "next", "prev", "act":
				var m = game.home.find_children("*", "Control", true, false).filter(func(c): return c.has_method("_pick_tab"))[0]
				if s == "gear":
					m._pick_tab(1)
				elif s == "inside":
					m._see()
				elif s == "act":
					m.starts[game.home.current_screen()].pressed.emit()
				else:
					m.steps[game.home.current_screen()][1 if s == "next" else 0].pressed.emit()
				await _wait(60)
				await _shot(nm)
			"back":
				game.home.back_screen()
				await _wait(20)
			"walk":
				game.review_walk()
				await _wait(6)
				await _shot(nm)
			"scope":
				game.review_scope()
				await _wait(6)
				await _shot(nm)
			"shot":
				game.review_shot()
				await _wait(3)
				print("SHOT phase after firing: ", game.phase)
				for part in ["early", "fly", "land", "glass", "show"]:
					if part in ["early", "land"]:
						await _until(func(): return game.phase != "film" or (game.film_now.get("k", 0.0) > 0.12 if part == "early" else game.film_now.get("part", "") == "glass"), 25.0)
						root.get_texture().get_image().save_png(out.path_join(nm + "_" + part + ".png"))
						continue
					await _until(func(): return game.phase != "film" or game.film_now.get("part", "") == part and game.film_now.get("k", 0.0) > (0.9 if part == "show" else (0.4 if part == "glass" else 0.6)), 25.0)
					await _shot(nm + "_" + part)
				await _until(func(): return game.phase != "film", 20.0)
				await _shot(nm + "_card")
			"flash":
				game.review_walk()
				game.engine.yaw += 0.7
				await _wait(6)
				game.engine.bolt = 0.0
				game.engine.kick = 0.0
				game._shoot()
				await process_frame
				root.get_texture().get_image().save_png(out.path_join(nm + ".png"))
				await _wait(9)
				await _shot(nm + "_smoke")
			"sun":
				var to: Vector3 = game.World.Look.sun_dir(game.world.look)
				game.engine.scoped = false
				game.engine.yaw = atan2(-to.x, -to.z) + 0.35
				game.engine.pitch = asin(to.y) - 0.30
				await _wait(40)
				await _shot(nm)
			"miss":
				game.engine.scoped = false
				game.world.puff(game.world._ground_along(game.engine.eye(), game.engine.facing(game.engine.yaw, -0.18)), "ground")
				await _wait(6)
				await _shot(nm)
			"close":
				game.review_near(false, 5.0)
				await _wait(6)
				await _shot(nm)
			"pause":
				game._on_pause()
				await _wait(12)
				await _shot(nm)
				game.home.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and (tr("RESUME") in b.text or "▶" in b.text))[0].pressed.emit()
				await _wait(6)
			"end":
				game.review_end()
				await _until(func(): return game.phase == "end", 15.0)
				await _until(func(): return game.result.shown > 3.0, 20.0)
				await _shot(nm)
			"pad":
				if game.pad:
					game.pad.set("force_show", true)
				await _shot(nm)
			"speed":
				var t := Time.get_ticks_usec()
				var k := 0
				while Time.get_ticks_usec() - t < 4000000:
					await process_frame
					k += 1
				print("SHOT speed %.1f ms a frame, scale %.2f, %d draw calls" % [(Time.get_ticks_usec() - t) / 1000.0 / k, game.view.scaling_3d_scale, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			_:
				if s.begins_with("hunt"):
					var t := Time.get_ticks_msec()
					game.review_hunt(int(s.substr(4)))
					await _wait(4)
					await _shot(nm + "_load")
					await _until(func(): return game.phase == "hunt", 40.0)
					print("SHOT loaded in %d ms" % (Time.get_ticks_msec() - t))
					await _wait(20)
					await _shot(nm)
	quit()

extends SceneTree

## Pictures of Road Rage races, many in one start (the computer drives; no sound, no taps):
##   godot --path . --audio-driver Dummy --script res://tools/shot_road_rage.gd -- <out_dir> <track>:<seconds>[:<what>] ...
## <what>: shield / shield_end / rage / rage_end / boost_end / drift / skull / two (split screen) / finish, set on the player's kart just before the picture.
## Also: cut<N> (just before shortcut N's bushes) / incut<N> (on it) / slip (in a slipstream) / coins (Coin Rush) / ko
## (Knockout, near a gate) / ghost (Time Trial with three ghosts).
## at<permille> (your kart at that part of the lap) / tun<N> (10 samples before tunnel N) / intun<N> (inside it) / lift<N>
## (on bridge N) / landmark (before Rome's great aqueduct) / side<permille> (from beside and above the road, no race).
## car-<id> (your kart is that vehicle, with the astronaut in it).
## menu:<screen>[:<step>...] = a menu screen: cup:<number>, garage, shop:<kind>:<number>, track:<mode>:<number>, modes, landing, result.
## bench:<track> instead of a picture = the average and the slowest frame over 6 seconds of racing (no frame limit).
## Run it with APPDATA on an empty folder: a race writes prefs and stats. RR_QUALITY=0..2 as in the game.

func _initialize() -> void:
	_run(OS.get_cmdline_user_args())

func _run(args: PackedStringArray) -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("STEP FAILED: this is a signed-in user folder; point APPDATA at an empty one")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	for i in 4:
		await process_frame
	change_scene_to_file("res://scenes/games/road_rage/road_rage.tscn")
	var game = null
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until:
		await process_frame
		if current_scene != null and current_scene.has_method("review_track"):
			game = current_scene
			if game.is_node_ready() and game.home != null:
				break
		elif current_scene != null and Engine.get_process_frames() > 30:
			change_scene_to_file("res://scenes/games/road_rage/road_rage.tscn")
	game.home.hide_home()
	for i in range(1, args.size()):
		var p := args[i].split(":")
		if p[0] == "bench":
			await _bench(game, int(p[1]))
			continue
		if p[0] == "menu":
			await _menu(game, p, args[0])
			continue
		var what := p[2] if p.size() > 2 else ""
		var began := Time.get_ticks_msec()
		game.review_track(int(p[0]), float(p[1]), {"rule": {"coins": "coins", "gold": "coins", "ko": "ko"}.get(what, "race")})
		began = Time.get_ticks_msec() - began
		for f in 12:
			await process_frame
		var k = game.engine.kart(0)
		if what.begins_with("car-"):      # your kart is another vehicle, e.g. 2:9:car-bus
			game.world.set_look(0, what.substr(4), Color("3aa0ff"), {"racer": "astronaut"})
			for f in 6:
				await process_frame
		if what in ["shop", "fans", "stand"]:      # a close look from the road (no race in the picture)
			var xf: Transform3D = game.world.get_meta(what)
			var cam := Camera3D.new()
			game.world.add_child(cam)
			var back := {"shop": 13.0, "fans": 6.5, "stand": 13.0}[what] as float
			cam.global_position = xf * Vector3(3.0, 0, back) + Vector3(0, 2.6, 0)
			cam.look_at(xf.origin + Vector3(0, 2.6 if what != "fans" else 0.9, 0))
			cam.fov = 60.0
			cam.make_current()
			game.home.hide_home()
			for hud in game.huds:
				hud.visible = false
			for f in 10:
				cam.make_current()
				await process_frame
		match what:
			"shield":
				k.shield_t = 8.0
			"shield_end":
				k.shield_t = 0.9
			"rage":
				k.rage_t = 4.0
			"rage_end":
				k.rage_t = 0.7
			"shield2":
				k.shield_t = 2.0
			"shield1":
				k.shield_t = 1.2
			"shield0":
				k.shield_t = 0.45
			"boost_end":
				k.boost_t = 0.2
			"skull":
				game.world.set_skin("voodoo")
				game._set_skin("voodoo")
			"two":
				game.review_versus()
				for f in 60:
					await process_frame
			"sky":      # a Skyfall about to land on the kart ahead
				var ahead = game.engine.kart(1)
				ahead.pos = k.pos + Vector2.from_angle(k.a) * 11.0
				ahead.idx = k.idx + 5
				ahead.safe_t = 0.0
				ahead.shield_t = 0.0
				ahead.place = 1
				k.item = game.Eng.SKYFALL
				k.item_n = 1
				game.engine._use_item(k)
				if not game.engine.objs.is_empty():
					game.engine.objs[-1].target = 1
				for f in 6:
					await process_frame
			"finish":
				k.human = true
				game.review_finish()
				for f in 25:
					await process_frame
		var spot := _spot(game, what)
		if spot >= 0 and what.begins_with("side"):
			var tk: Dictionary = game.engine.track
			var cam := Camera3D.new()
			game.world.add_child(cam)
			var d: Vector2 = tk.dir[spot]
			var r: Vector2 = tk.right[spot]
			cam.global_position = tk.pos[spot] + Vector3(r.x, 0, r.y) * 34.0 - Vector3(d.x, 0, d.y) * 26.0 + Vector3(0, 17, 0)
			cam.look_at(tk.pos[spot] + Vector3(d.x, 0, d.y) * 22.0)
			cam.fov = 65.0
			cam.far = 900.0
			for hud in game.huds:
				hud.visible = false
			for f in 6:
				cam.make_current()
				await process_frame
		elif spot >= 0:
			_put(game, k, spot)
			for f in 3:
				await process_frame
		elif what.begins_with("check"):      # 30 m before checkpoint <n> (check0 = before the finish line)
			var tr: Dictionary = game.engine.track
			var c := int(what.trim_prefix("check"))
			var at: int = posmod((int(tr.checks[c - 1]) if c > 0 else 0) - 15, int(tr.n))
			k.pos = Vector2(tr.pos[at].x, tr.pos[at].z)
			k.idx = at
			k.prog = floorf(k.prog / float(tr.n)) * float(tr.n) + at
			k.a = (tr.dir[at] as Vector2).angle()
			k.vel = (tr.dir[at] as Vector2) * 20.0
			k.br = -1
			game.world.snap_cameras()
			for f in 3:
				await process_frame
		elif what.begins_with("grid"):     # on the grid, <n> tenths of a second before (grid12) or after (gridgo) the lights go green
			game.review_track(int(p[0]), 0.0)
			game.engine.t = -float(what.trim_prefix("grid")) / 10.0 if what != "gridgo" else 0.35
			game.engine.kart(0).rev = 0.7
			game.engine.kart(0).human = true
			for h in game.huds:
				h.reset()
			for f in 2:
				await process_frame
		elif what.begins_with("mouth"):      # a look down on where shortcut N leaves the road (mouthout<N>: where it comes back)
			var close := what.begins_with("mouthnear")       # mouthnear<N> / mouthnearout<N>: the same from close by and low
			what = what.replace("mouthnear", "mouth")
			var leaving := not what.begins_with("mouthout")
			var mc: Dictionary = game.engine.track.cuts[int(what.trim_prefix("mouthout").trim_prefix("mouth"))]
			var mj := int(mc.a) + 3 if leaving else int(mc.b) - 3
			var md2: Vector2 = mc.dir[mj] * (1.0 if leaving else -1.0)
			var mcam := Camera3D.new()
			game.world.add_child(mcam)
			mcam.global_position = (mc.pos[mj] as Vector3) + (Vector3(-md2.x * 17.0, 9.0, -md2.y * 17.0) if not close else Vector3(-md2.x * 9.0, 3.4, -md2.y * 9.0))
			mcam.look_at((mc.pos[mj] as Vector3) + Vector3(md2.x * 3.0, 0, md2.y * 3.0))
			mcam.fov = 65.0
			for cv in game.world.extras.covers:
				cv.node.visible = false
			for hud in game.huds:
				hud.visible = false
			for f in 8:
				mcam.make_current()
				await process_frame
		elif what.begins_with("cut") or what.begins_with("incut"):
			var cut_no := int(what.trim_prefix("in").trim_prefix("cut"))
			if cut_no >= game.engine.track.cuts.size():
				print("no such shortcut: ", p)
				continue
			var c: Dictionary = game.engine.track.cuts[cut_no]
			var at: int = posmod(int(c.i0) - 9, int(game.engine.track.n))
			var sp: Vector3 = game.engine.track.pos[at]
			var lap := floorf(k.prog / float(game.engine.track.n))
			k.pos = Vector2(sp.x, sp.z)
			k.idx = at
			k.prog = lap * float(game.engine.track.n) + at
			k.a = (game.engine.track.dir[at] as Vector2).angle()
			k.vel = (game.engine.track.dir[at] as Vector2) * 20.0
			k.br = -1
			k.plan = int(what.trim_prefix("in").trim_prefix("cut"))
			game.world.snap_cameras()
			var stop := 200 if what.begins_with("in") else 3
			for f in stop:
				if k.br >= 0 and k.bi > int(c.n) * 0.4:
					break
				await process_frame
		elif what == "slip":
			var o = game.engine.kart(1)      # held seven metres ahead for a second
			for f in 14:
				var fw := Vector2.from_angle(k.a)
				k.item = -1
				k.boost_t = 0.0
				k.f = maxf(k.f, 26.0)
				k.vel = fw * 26.0
				o.pos = k.pos + fw * 7.5
				o.a = k.a
				o.idx = k.idx + 3
				o.vel = k.vel
				o.f = k.f
				for z in [2, 3, 4, 5]:
					game.engine.kart(z).pos = k.pos - fw * (30.0 + z * 6.0)
				await process_frame
			print("SHOT (drafting ", k.drafting, " ", k.draft_t, ")")
		elif what == "ghost":
			game.ghosts.begin()
			var e = game.engine
			var rec: Array = []
			for g in 3:
				game.ghosts.begin()
				var gk = e.kart(g + 1)
				for f in 400:
					e.step(1.0 / 60.0)
					game.ghosts.record(gk, f / 60.0)
				rec.append({"kind": game.ghosts.KINDS[g], "raw": game.ghosts._rec.duplicate(), "ms": 60000, "name": "X"})
			e.t = 0.0
			for g in 3:
				e.kart(g + 1).pos += Vector2(9999, 9999)
			var r0: PackedByteArray = rec[0].raw
			k.pos = Vector2(r0.decode_s16(0), r0.decode_s16(2)) / 20.0
			k.idx = r0.decode_u16(8)
			k.a = r0.decode_s16(6) / 10000.0
			k.vel = Vector2.from_angle(k.a) * 27.0
			k.f = 27.0
			game.world.add_ghosts(rec)
			game.world.snap_cameras()
			for f in 20:
				await process_frame
		elif what == "drift":
			for f in 600:   # until the kart is well into a drift
				if k.drift != 0 and k.charge > 1.2:
					break
				await process_frame
		else:
			for f in 2:
				await process_frame
		await RenderingServer.frame_post_draw
		var name := "t%02d_%s%s.png" % [int(p[0]), p[1], ("_" + what) if what != "" else ""]
		root.get_texture().get_image().save_png(args[0].path_join(name))
		if what == "skull":
			game._set_skin("classic")
		print("SHOT ", name, "  made in ", began, " ms  fps ", Engine.get_frames_per_second(), "  draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit(0)

## The sample a picture is taken at, or -1.
func _spot(game, what: String) -> int:
	var tr: Dictionary = game.engine.track
	var n := int(tr.n)
	if what == "landmark":
		return posmod(int(game.world.get_meta("landmark", 0)) - 30, n)
	if what == "arena":
		return int(game.world.get_meta("arena", 0))
	if what == "gold":        # before the first coin worth five (Coin Rush)
		for c in game.engine.coins:
			if int(c.v) > 1:
				var near := 0
				for j in n:
					if tr.pos[j].distance_squared_to(c.pos) < tr.pos[near].distance_squared_to(c.pos):
						near = j
				return posmod(near - 9, n)
	if what == "ad":
		return posmod(int(game.world.get_meta("ad", 0)) - 14, n)
	for q in [["intun", "tunnels", 0.5], ["tun", "tunnels", -1.0], ["lift", "lifts", 0.4]]:
		if what.begins_with(q[0]):
			var l: Array = tr[q[1]]
			var i := int(what.trim_prefix(q[0]))
			if i >= l.size():
				return -1
			return posmod(int(l[i].a) - 13, n) if q[2] < 0.0 else int(lerpf(l[i].a, l[i].b, q[2]))
	for q in ["at", "side"]:
		if what.begins_with(q) and what.trim_prefix(q).is_valid_int():
			return posmod(int(what.trim_prefix(q)) * n / 1000, n)
	return -1

func _put(game, k, at: int) -> void:
	var tr: Dictionary = game.engine.track
	k.pos = Vector2(tr.pos[at].x, tr.pos[at].z)
	k.idx = at
	k.prog = floorf(k.prog / float(tr.n)) * float(tr.n) + at
	k.a = (tr.dir[at] as Vector2).angle()
	k.vel = (tr.dir[at] as Vector2) * 20.0
	k.br = -1
	game.world.snap_cameras()

func _bench(game, track: int) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game.review_track(track, 6.0)
	for f in 20:
		await process_frame
	var t0 := Time.get_ticks_usec()
	var last := t0
	var worst := 0
	var frames := 0
	while last - t0 < 6000000:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		frames += 1
	print("SHOT bench track %d: %.1f ms average (%.0f fps), slowest %.0f ms, %d draw calls, %d tris" % [track, (last - t0) / 1000.0 / frames, frames * 1e6 / (last - t0), worst / 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func _menu(game, p: PackedStringArray, out: String) -> void:
	game.racing = false
	game.home.show_home()
	var todo: Array = [game]
	var m: Node = null
	while not todo.is_empty() and m == null:
		var n: Node = todo.pop_back()
		if n.has_method("_refresh_garage"):
			m = n
		todo.append_array(n.get_children())
	if p[1] == "over":
		game.prefs.name = "nico"
	if p[1] == "over":        # the card after a cup's last race / after its Coin Rush (menu:over:bonus)
		game.home.hide_home()
		if p.size() > 2:
			game.review_bonus_over()
		else:
			game.review_cup_over()
		for f in 330:        # (the badge toast is gone by then)
			await process_frame
	if p[1] == "podium":      # menu:podium:<cup>:<my place 1-4>:<tenths of a second>
		game.home.hide_home()
		game.review_cup_over(int(p[2]), int(p[3]))
		var until := Time.get_ticks_msec() + 60000
		while (game.podium == null or game.podium.t < int(p[4]) / 10.0) and Time.get_ticks_msec() < until:
			await process_frame
		print("SHOT podium at ", game.podium.t if game.podium != null else -1.0)
	if p.size() > 2 and p[1] == "track":
		m.pick_mode = p[2]
		if p.size() > 3:
			game.prefs.track = int(p[3])
	if p.size() > 2 and p[1] == "cup":
		game.prefs.cup = int(p[2])
		game.prefs.cups = {"rookie": 1, "rage": 2, "voyager": 3, "heritage": 1, "longhaul": 4} if p.size() > 3 else {}   # cup:4:won = some cups raced
	game.prefs.coins = 850
	if OS.has_environment("RR_SKULL"):
		game._set_skin("voodoo")
	if not p[1] in ["over", "podium"]:
		game.home.go_screen(p[1])
	for f in (30 if p[1] != "podium" else 0):
		await process_frame
	if p.size() > 3 and p[1] == "shop":
		m._pick_kind(p[2])
		m._step_car(int(p[3]) - m.car_i)
	if p.size() > 2 and p[1] == "cup":
		m.cup_pick = int(p[2])
		m._refresh_picks()
	for f in (40 if p[1] != "podium" else 1):
		await process_frame
	await RenderingServer.frame_post_draw
	var name := "menu_" + "_".join(p.slice(1)) + ".png"
	root.get_texture().get_image().save_png(out.path_join(name))
	print("SHOT ", name)
	game.home.hide_home()

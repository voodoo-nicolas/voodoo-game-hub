extends SceneTree

## Mini Racers: pictures of the courses for review, without playing.
##   --script res://tools/mini_racers_shots.gd -- --out=DIR [--tracks=0,3] [--at=0.02,0.3] [--skin=voodoo] [--size=1280x720]
##   [--top] a map view from above · [--beasts] each animal at its best moment · [--front] seen from ahead of the car (hub pictures) · [--time] prints how long building took
## Run it windowed on a hidden desktop (tools/hidden_run.py) with --audio-driver Dummy.

const Eng = preload("res://scripts/games/mini_racers/mini_racers_engine.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const World = preload("res://scripts/games/mini_racers/mini_racers_world.gd")

var args := {}
var view: SubViewport

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		args[p[0]] = p[1] if p.size() > 1 else "1"
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _snap(name: String) -> void:
	await _wait(3)
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.get("out", "user://"), name], 0.86)

func _run() -> void:
	if Looks.detail() == null:          # not imported yet in this checkout: straight from the file
		var img := Image.load_from_file(ProjectSettings.globalize_path(Looks.DETAIL))
		img.generate_mipmaps()
		Looks._detail = ImageTexture.create_from_image(img)
	var s: PackedStringArray = str(args.get("size", "1280x720")).split("x")
	var vp := SubViewport.new()          # its own picture size, whatever the window does
	vp.size = Vector2i(int(s[0]), int(s[1]))
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	view = vp
	var w = World.new()
	w.skin = str(args.get("skin", "classic"))
	vp.add_child(w)
	await _wait(2)
	var list: Array = Array(str(args.get("tracks", "0")).split(",")).map(func(x): return int(x))
	for ti in list:
		var e = Eng.new()
		e.setup(ti, 1, 1, false, 6, 7, {"rule": str(args.get("rule", "race"))})
		var t0 := Time.get_ticks_msec()
		w.load_race(e)
		var built := Time.get_ticks_msec() - t0
		w.add_camera(0)
		w.cams[0].cam.make_current()
		var id := str(Tracks.TRACKS[ti].id)
		print("%s: built in %d ms, things %s, legs %d" % [id, built, w.rooms.counts, w.rooms.legs.size()])
		if args.has("top"):
			var cam: Camera3D = w.cams[0].cam
			w.cams.clear()
			var lo: Vector2 = w.rooms.lo
			var hi: Vector2 = w.rooms.hi
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = maxf(hi.y - lo.y, (hi.x - lo.x) * float(view.size.y) / view.size.x) * 1.02
			cam.position = Vector3((lo.x + hi.x) / 2.0, 120, (lo.y + hi.y) / 2.0)
			cam.rotation = Vector3(-PI / 2.0, 0, 0)
			await _snap("%02d_%s_top" % [ti, id])
			cam.queue_free()
			continue
		var n := int(e.track.n)
		if args.has("time"):          # what a frame costs, driving half a lap
			RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
			var g: Array = []
			var c: Array = []
			for f in 70:
				e.t = 8.0 + f * 0.05
				_place(e, int(n * (0.02 + f / 140.0)))
				w.snap_cameras()
				w.update(0.016)
				await process_frame
				if f > 9:
					g.append(RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))
					c.append(RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()))
			g.sort()
			c.sort()
			print("   gpu ms middle %.1f, slowest tenth %.1f | cpu ms %.1f | draws %d, tris %dk" % [g[g.size() / 2], g[g.size() * 9 / 10], c[c.size() / 2],
				vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
			continue
		if args.has("beasts"):
			for b in e.beasts:
				e.t = 20.0
				var when := 20.0
				match str(b.kind):
					"cat":
						while when < 40.0 and not bool(Eng.Beasts.cat(b, when).live):
							when += 0.05
						if args.get("beasts") == "warn":
							when -= 0.5
					"dog":
						while when < 60.0 and absf((Eng.Beasts.dog(b, when).at - b.pos).dot(b.right)) > 7.0:
							when += 0.1
					"spider":
						b.go = when - 1.1
					"roller", "vacuum", "train":
						while when < 60.0:
							var c: Dictionary = (Eng.Beasts.roller(b, when) if b.kind == "roller" else (Eng.Beasts.train(b, when) if b.kind == "train" else Eng.Beasts.vacuum(b, when)))
							if c.on and absf(float(c.x)) < 6.0:
								break
							when += 0.05
				e.t = when
				_place(e, int(b.i) - int(args.get("back", "12")))
				w.snap_cameras()
				w.update(0.5)
				w.snap_cameras()
				w.update(0.0)
				if args.has("front"):      # the hub's tile and cover: low, ahead of the car, the beast behind it
					var q: PackedStringArray = str(args.front).split(",") if str(args.front) != "1" else PackedStringArray(["6.0", "1.3", "2.2", "2.6"])
					var k = e.karts[0]
					var f := Vector3(cos(k.a), 0, sin(k.a))
					var r := Vector3(-f.z, 0, f.x)
					var at := Vector3(k.pos.x, k.y, k.pos.y)
					var cam: Camera3D = w.cams[0].cam
					cam.global_position = at + f * float(q[0]) + r * float(q[2]) + Vector3.UP * float(q[1])
					cam.look_at(at + Vector3.UP * float(q[3]) - f * 4.0)
					cam.fov = 62.0
				await _snap("%02d_%s_%s%d" % [ti, id, b.kind, b.id])
			continue
		for f in str(args.get("at", "0.02,0.25,0.5,0.75")).split(","):
			e.t = 8.0 + float(f) * 20.0
			_place(e, int(float(f) * n))
			w.snap_cameras()
			w.update(0.016)
			await _snap("%02d_%s_%03d" % [ti, id, int(float(f) * 1000)])
	quit()

## Everybody in a loose bunch round sample i.
func _place(e, i: int) -> void:
	var n := int(e.track.n)
	for k in e.karts:
		var j: int = posmod(i + [0, 4, 7, 12, 17, 25][k.id] * (-1 if args.has("front") else 1), n)
		var d: float = [0.0, 2.6, -2.8, 1.0, -1.5, 2.0][k.id]
		var p: Vector3 = Tracks.at(e.track, j, d)
		if e.track.hole[j] == 1:
			p.y += 6.0
		k.pos = Vector2(p.x, p.z)
		k.y = p.y
		k.idx = j
		k.d = d
		k.a = (e.track.dir[j] as Vector2).angle()
		k.f = 25.0
		k.vel = e.track.dir[j] * 25.0

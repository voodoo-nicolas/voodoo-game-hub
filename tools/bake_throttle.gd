extends SceneTree

## Throttle's menu pictures, made with the game itself (self-made, no outside art): a photo of every course, the
## Landing's big one, a cut-out of every bike and rider, and the ten trophies in gold, silver and bronze. Written as
## webp to <out_dir> (games/throttle/pics/). Run it again after a course, a bike or a cup changed its look:
##   godot --path . --rendering-method forward_plus --audio-driver Dummy --resolution 1280x720 --script res://tools/bake_throttle.gd -- <out_dir> <what> ...
## <what>: tracks[:<from>-<to>] | hero | bikes | riders | cups[:<id>]. APPDATA on an empty folder, as for shot_throttle.gd.

const World = preload("res://scripts/games/throttle/throttle_world.gd")
const Eng = preload("res://scripts/games/throttle/throttle_engine.gd")
const Bikes = preload("res://scripts/games/throttle/throttle_bikes.gd")
const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")

## What each photo shows: [the kind of place, how far through it the leader is (0..1), the side the camera stands on,
## metres before the bike, metres beside it, camera height against the bike, trick (-1 none), how far into it].
const SHOTS := {
	"hero": ["mega", 0.5, 1.0, 2.5, 3.5, 0.0, 2, 0.35],
	"pinewood": ["table", 0.55, 1.0, 3.6, 2.4, -0.3, 3, 0.12], "creekside": ["stream", 0.26, -1.0, 4.2, 2.3, 0.7, -1, 0.0],
	"timberline": ["mega", 0.5, -1.0, 3.4, 2.8, 0.1, 6, 0.28], "dunes": ["table", 0.5, -1.0, 3.6, 2.4, -0.3, 2, 0.35],
	"redrock": ["gorge", 0.5, 1.0, 3.6, 2.6, 0.1, 0, 0.3], "oldmine": ["mega", 0.5, -1.0, 3.6, 2.4, 0.0, 3, 0.2],
	"monsoon": ["mud", 0.5, 1.0, 4.2, 2.2, 0.35, -1, 0.0], "riverrun": ["river", 0.5, 1.0, 4.2, 2.6, 0.45, -1, 0.0],
	"fernfalls": ["table", 0.5, -1.0, 3.6, 2.2, -0.2, 1, 0.34], "glacier": ["stream", 0.5, -1.0, 4.4, 2.0, 0.6, -1, 0.0],
	"whiteout": ["table", 0.55, 1.0, 3.4, 2.7, 0.0, 3, 0.13], "frostpeak": ["cliff", 0.4, -1.0, 3.6, 2.6, 0.1, 8, 0.45],
	"blackcone": ["lava", 0.45, 1.0, 3.8, 2.6, 0.5, -1, 0.0], "emberline": ["mega", 0.5, -1.0, 3.6, 2.6, -0.1, 7, 0.33],
	"elkpass": ["mega", 0.55, 1.0, 3.6, 2.4, 0.1, 3, 0.2], "wolfcreek": ["river", 0.45, -1.0, 4.2, 2.3, 0.5, -1, 0.0],
	"brokenridge": ["cliff", 0.4, 1.0, 3.6, 2.8, 0.1, 9, 0.24],
	"sawmill": ["mega", 0.5, 1.0, 3.6, 2.5, -0.1, 5, 0.3], "scorpion": ["table", 0.5, -1.0, 3.6, 2.4, -0.3, 1, 0.34],
	"sidewinder": ["cliff", 0.4, 1.0, 3.6, 2.7, 0.1, 6, 0.28], "vinedrop": ["river", 0.5, -1.0, 4.2, 2.5, 0.45, -1, 0.0],
	"orchid": ["stream", 0.3, 1.0, 4.2, 2.3, 0.6, -1, 0.0], "polar": ["mega", 0.5, -1.0, 3.5, 2.6, 0.0, 2, 0.35],
	"icefall": ["cliff", 0.4, -1.0, 3.6, 2.7, 0.1, 9, 0.24], "caldera": ["lava", 0.45, -1.0, 3.8, 2.6, 0.5, -1, 0.0],
	"stadium": ["mega", 0.5, -1.0, 3.6, 2.5, -0.3, 7, 0.33], "ashfall": ["mega", 0.5, 1.0, 3.6, 2.6, -0.1, 3, 0.2],
	"arena": ["mega", 0.5, 1.0, 3.6, 2.4, -0.3, 4, 0.72], "school": ["table", 0.5, 1.0, 3.8, 2.4, -0.1, -1, 0.0],
}

var out := ""

func _initialize() -> void:
	_run(OS.get_cmdline_user_args())

func _save(im: Image, name: String, q: float) -> void:
	im.save_webp(out.path_join(name + ".webp"), true, q)
	print("SHOT ", name)

func _run(args: PackedStringArray) -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("STEP FAILED: this is a signed-in user folder; point APPDATA at an empty one")
		quit(2)
		return
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	for i in 3:
		await process_frame
	for a in args.slice(1):
		var p := a.split(":")
		match p[0]:
			"tracks":
				var r := (p[1] if p.size() > 1 else "0-%d" % (Tracks.count() - 1)).split("-")
				for ti in range(int(r[0]), int(r[-1]) + 1):
					await _course(ti, "track_" + str(Tracks.TRACKS[ti].id), 640, 400)
			"hero":
				await _course(4, "hero", 1280, 720)
			"bikes", "riders":
				await _wearables(p[0])
			"cups":
				await _cups(p[1] if p.size() > 1 else "")
	quit(0)

## A picture with a jump in it: the biggest feature that throws a bike up; else a bend.
func _course(ti: int, name: String, w: int, h: int) -> void:
	var hero := name == "hero"
	var world = World.new()
	root.add_child(world)
	var e = Eng.new()
	e.setup(ti, 0, 1, false, 6, 11)
	e.people_n = 0
	world.looks = {}
	for i in 6:
		world.looks[i] = {"bike": ["ridge", "ranger", "ridge", "retro", "ridge", "jet"][i], "rider": "racer" if i % 2 == 0 else "comet", "col": Bikes.GRID[[5, 1, 2, 3, 4, 0][i]]}
	world.load_race(e)
	var tr: Dictionary = e.track
	var n: int = tr.n
	var sh: Array = SHOTS[name.trim_prefix("track_")]
	var best: Dictionary = {}
	for want in [[sh[0]], ["mega", "table", "double", "drop"]]:
		for f in tr.feats:
			if str(f.kind) in want and (best.is_empty() or float(f.size) > float(best.size)):
				best = f
		if not best.is_empty():
			break
	if str(sh[0]) == "mud":      # the longest wallow
		var run := 0
		var top := 0
		for i in n * 2:
			run = run + 1 if tr.kind[i % n] == Tracks.MUD else 0
			if run > top and i >= run:
				top = run
				best = {"kind": "mud", "i": i - run + 1, "n": run, "size": 1.0}
	var flies: bool = not str(best.kind) in ["mud", "stream", "river", "garden", "rocks", "roll", "log", "whoops"]
	var i0: int = posmod(int(best.i) + int(int(best.n) * float(sh[1])), n)
	e.t = 4.0
	var spots := [[0, 0.0, 1.5], [-5, sh[2] * -2.1, 1.0], [-10, sh[2] * 0.9, 0.4], [-14, sh[2] * -1.2, 0.0], [-19, sh[2] * 1.4, 0.0], [-23, sh[2] * -2.2, 0.0]]
	for z in 6:
		var b = e.bike(z)
		var i := posmod(i0 + int(spots[z][0]), n)
		var at := Tracks.at(tr, i, float(spots[z][1]))
		b.idx = i
		b.s = i
		b.d = float(spots[z][1])
		b.pos = Vector2(at.x, at.z)
		var stand := at.y
		if best.kind in ["gorge", "lava"]:      # over the hole, not in it
			stand = maxf(stand, Tracks.at(tr, int(best.i) + 9, 0.0).y)
		b.y = stand + (float(spots[z][2]) * (1.5 if best.kind in ["mega", "cliff", "gorge"] else 1.0) if flies else 0.0)
		b.a = (tr.dir[i] as Vector2).angle() + [0.0, 0.05, -0.04, 0.03, -0.05, 0.04][z]
		b.f = 22.0
		b.vel = Vector2.from_angle(b.a) * 22.0
		b.air = b.y > at.y + 0.3
		b.air_t = 0.6
		b.in_gas = true
		b.pitch = 0.2 if b.air else atan(b.grade)
		if z == 0 and b.air and int(sh[6]) >= 0:
			b.trick = int(sh[6])
			b.trick_t = float(sh[7])
			b.trick_dir = -float(sh[2])
	for f in 8:
		world.update(0.05)
	var cam := Camera3D.new()
	world.add_child(cam)
	var lead := Vector3(e.bike(0).pos.x, e.bike(0).y, e.bike(0).pos.y)
	var side: Vector2 = tr.right[i0]
	var on: Vector2 = tr.dir[i0]
	var eye := lead + Vector3(on.x, 0, on.y) * float(sh[3]) + Vector3(side.x, 0, side.y) * float(sh[2]) * float(sh[4])
	eye.y = maxf(maxf(world._floor_at(eye), Tracks.at(tr, posmod(i0 + 4, n), 0.0).y) + 0.55, lead.y + 0.9 + float(sh[5]))
	cam.global_position = eye
	var aim := lead + Vector3(on.x, 0, on.y) * -1.2 + Vector3(0, 0.75, 0)
	if hero:      # the bike stands right of the middle: the words have the left
		aim += Vector3(side.x, 0, side.y) * 1.5
	cam.look_at(aim)
	cam.fov = 56.0
	cam.far = 1400.0
	root.size = Vector2i(1280, 800 if not hero else 720)
	for f in 5:
		cam.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(w, h, Image.INTERPOLATE_LANCZOS)
	im.adjust_bcs(1.05, 1.08, 1.12)
	_save(im, name, 0.74 if not hero else 0.82)
	world.queue_free()
	await process_frame

func _studio(w: int, h: int) -> SubViewport:
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.size = Vector2i(w, h)
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	return v

func _shoot(v: SubViewport, w: int, h: int) -> Image:
	for f in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := v.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.fix_alpha_edges()
	# cut to what is really there, then fitted into w x h with a little air (standing on the lower edge)
	var lo := Vector2i(im.get_size())
	var hi := Vector2i.ZERO
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x, y).a > 0.45:
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x, y))
	im = im.get_region(Rect2i(lo - Vector2i.ONE * 3, hi - lo + Vector2i.ONE * 7))
	var k := minf((w - 8.0) / im.get_width(), (h - 8.0) / im.get_height())
	im.resize(int(im.get_width() * k), int(im.get_height() * k), Image.INTERPOLATE_LANCZOS)
	var page := Image.create(w, h, false, Image.FORMAT_RGBA8)
	page.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i((w - im.get_width()) / 2, h - 4 - im.get_height()))
	return page

func _wearables(kind: String) -> void:
	var v := _studio(720, 560)
	var w = World.new()
	v.add_child(w)
	w.preview("ridge", Bikes.GRID[5], {})
	w._env.background_mode = Environment.BG_CLEAR_COLOR
	w._env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	w._env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w._env.ambient_light_energy = 0.8
	w._env.glow_enabled = false
	for c in w.find_children("*", "MeshInstance3D", true, false):
		if not w._preview.is_ancestor_of(c):
			c.visible = false
	var cam: Camera3D = v.get_camera_3d()
	var all: Array = Bikes.BIKES if kind == "bikes" else Bikes.RIDERS
	for i in all.size():
		var id := str(all[i].id)
		if kind == "bikes":
			w.preview(id, Bikes.GRID[[5, 1, 0, 2, 0, 2, 4, 3][i % 8]], {})
			cam.fov = 32.0
			cam.look_at_from_position(Vector3(-4.4, 1.7, -2.7), Vector3(0, 0.72, 0))
		else:
			w.preview("ridge", Bikes.GRID[[5, 1, 3, 0, 2, 4][i % 6]], {"rider": id})
			cam.fov = 17.0
			cam.look_at_from_position(Vector3(-2.6, 1.9, -5.0), Vector3(0, 1.32, 0.0))
		w._preview.rotation.y = 0.0
		w._preview.rider.visible = kind == "riders"
		if w._preview.shadow != null:
			w._preview.shadow.visible = false
		var im: Image = await _shoot(v, 288, 200)
		_save(im, ("bike_" if kind == "bikes" else "rider_") + id, 0.86)
	v.queue_free()
	await process_frame

# ---------- trophies ----------

var _st: SurfaceTool

## A turned shape: `prof` = [radius, height] from the bottom up; `lobes` > 0 gives it flutes.
func _lathe(prof: Array, seg: int = 48, lobes: int = 0, deep: float = 0.06, x := Transform3D.IDENTITY) -> void:
	for i in prof.size() - 1:
		for k in seg:
			var q: Array = []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = TAU * c[1] / seg
				var r: float = prof[c[0]][0]
				if lobes > 0:
					r *= 1.0 + deep * cos(a * lobes)
				q.append(x * Vector3(sin(a) * r, prof[c[0]][1], cos(a) * r))
			for t in [[0, 1, 2], [0, 2, 3]]:
				for z in t:
					_st.add_vertex(q[z])

## A bent tube along points.
func _tube(pts: Array, r: float, seg: int = 10) -> void:
	for i in pts.size() - 1:
		for k in seg:
			var q: Array = []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var p: Vector3 = pts[c[0]]
				var d: Vector3 = (pts[mini(c[0] + 1, pts.size() - 1)] - pts[maxi(c[0] - 1, 0)]).normalized()
				var n := d.cross(Vector3(0, 0, 1)).normalized()
				var b := d.cross(n)
				var a: float = TAU * c[1] / seg
				q.append(p + (n * cos(a) + b * sin(a)) * r)
			for t in [[0, 1, 2], [0, 2, 3]]:
				for z in t:
					_st.add_vertex(q[z])

## A flat shape pushed out `deep` thick, facing the camera.
func _plate(pts: PackedVector2Array, z: float, deep: float) -> void:
	var tri := Geometry2D.triangulate_polygon(pts)
	for side in [-1.0, 1.0]:
		for i in range(0, tri.size(), 3):
			var o := [0, 1, 2] if side < 0.0 else [0, 2, 1]
			for k in o:
				var p := pts[tri[i + k]]
				_st.add_vertex(Vector3(p.x, p.y, z + side * deep / 2.0))
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var q := [Vector3(a.x, a.y, z - deep / 2.0), Vector3(b.x, b.y, z - deep / 2.0), Vector3(b.x, b.y, z + deep / 2.0), Vector3(a.x, a.y, z + deep / 2.0)]
		for k in [0, 1, 2, 0, 2, 3]:
			_st.add_vertex(q[k])

func _box(c: Vector3, s: Vector3) -> void:
	_plate(PackedVector2Array([Vector2(c.x - s.x / 2, c.y - s.y / 2), Vector2(c.x + s.x / 2, c.y - s.y / 2), Vector2(c.x + s.x / 2, c.y + s.y / 2), Vector2(c.x - s.x / 2, c.y + s.y / 2)]), c.z, s.z)

func _ball(c: Vector3, r: float) -> void:
	var prof: Array = []
	for i in 13:
		var a := -PI / 2.0 + PI * i / 12.0
		prof.append([cos(a) * r, sin(a) * r])
	_lathe(prof, 24, 0, 0.0, Transform3D(Basis.IDENTITY, c))

func _star(n: int, r0: float, r1: float, c: Vector2, turn: float = 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n * 2:
		var a := PI / 2.0 + turn + PI * i / n
		p.append(c + Vector2(cos(a), sin(a)) * (r0 if i % 2 == 0 else r1))
	return p

func _handles(y0: float, y1: float, out_: float, r: float, x0: float, x1: float) -> void:
	for s in [-1.0, 1.0]:
		var pts: Array = []
		for i in 17:
			var u := i / 16.0
			var bulge := sin(u * PI)
			pts.append(Vector3(s * (lerpf(x0, x1, u) + out_ * bulge), lerpf(y0, y1, u) + 0.1 * bulge * bulge, 0))
		_tube(pts, r)

const BOWL := [[0.1, 0.0], [0.16, 0.05], [0.42, 0.22], [0.66, 0.5], [0.76, 0.86], [0.8, 1.2], [0.86, 1.24], [0.86, 1.3], [0.78, 1.3], [0.7, 0.9], [0.0, 0.6]]
const FOOT := [[0.52, -0.78], [0.52, -0.72], [0.4, -0.66], [0.16, -0.5], [0.1, -0.28], [0.17, -0.2], [0.17, -0.14], [0.1, -0.06], [0.1, 0.02]]

## The metal of one cup: each has the sign of its region.
func _trophy(id: String) -> void:
	match id:
		"backwoods":      # forest: a cup with a fir tree growing out of it
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.3, 0.08], [0.6, 0.34], [0.7, 0.62], [0.72, 0.72], [0.62, 0.72], [0.0, 0.56]])
			_handles(0.62, 0.16, 0.34, 0.055, 0.68, 0.46)
			for k in 3:
				_lathe([[0.46 - k * 0.11, 0.72 + k * 0.28], [0.06, 1.12 + k * 0.28]], 24, 8, 0.1)
		"wilderness":     # antlers over a rough bowl, a star between them: north
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.34, 0.07], [0.6, 0.3], [0.66, 0.56], [0.7, 0.64], [0.58, 0.64], [0.0, 0.5]], 48, 7, 0.05)
			for s in [-1.0, 1.0]:
				var beam: Array = []
				for i in 15:
					var u := i / 14.0
					beam.append(Vector3(s * (0.2 + 0.72 * sin(u * 2.3)), 0.58 + 1.22 * u, -0.05 * sin(u * PI)))
				_tube(beam, 0.055)
				_ball(beam[-1], 0.05)
				for q in [[3, 0.14, 0.46], [6, 0.12, 0.42], [9, 0.02, 0.38], [12, -0.12, 0.26]]:
					var a: Vector3 = beam[q[0]]
					var tip := a + Vector3(s * float(q[1]) * -1.4, float(q[2]), 0)
					_tube([a, a.lerp(tip, 0.5) + Vector3(s * 0.05, -0.03, 0), tip], 0.036, 8)
					_ball(tip, 0.034)
			_plate(_star(4, 0.27, 0.08, Vector2(0, 1.5)), 0.0, 0.1)
		"canyon":         # desert: mesas on a dish, a wheel in front of the sun
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.4, 0.06], [0.8, 0.26], [0.9, 0.42], [0.9, 0.5], [0.0, 0.46]])
			_plate(PackedVector2Array([Vector2(-0.8, 0.46), Vector2(-0.66, 0.94), Vector2(-0.34, 0.94), Vector2(-0.24, 0.66), Vector2(-0.12, 0.66), Vector2(-0.04, 1.3), Vector2(0.34, 1.3), Vector2(0.46, 0.74), Vector2(0.62, 0.74), Vector2(0.78, 0.46)]), 0.0, 0.42)
			_wheel(Vector2(0.42, 1.42), 0.2, 0.1)
		"monsoon":        # jungle: great leaves round a bowl, a drop above
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.34, 0.1], [0.5, 0.36], [0.46, 0.66], [0.5, 0.78], [0.4, 0.78], [0.0, 0.6]], 48, 6, 0.06)
			for s in [-1.0, 1.0]:
				for i in 3:
					var a: float = 0.35 + i * 0.42
					var c := Vector2(s * 0.42, 0.5)
					var d := Vector2(s * cos(a), sin(a))
					var nn := Vector2(-d.y, d.x)
					_plate(PackedVector2Array([c, c + d * 0.3 + nn * 0.13, c + d * 0.62 + nn * 0.1, c + d * 0.9, c + d * 0.62 - nn * 0.1, c + d * 0.3 - nn * 0.13]), 0.04 * i, 0.06)
			_lathe([[0.0, 0.8], [0.2, 0.95], [0.25, 1.1], [0.18, 1.28], [0.0, 1.62]])
		"summit":         # snow: a peak on a chalice, a flag at its top
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.3, 0.08], [0.66, 0.34], [0.74, 0.5], [0.74, 0.56], [0.0, 0.5]])
			_plate(PackedVector2Array([Vector2(-0.72, 0.54), Vector2(-0.42, 0.98), Vector2(-0.28, 0.86), Vector2(0.02, 1.4), Vector2(0.28, 0.96), Vector2(0.42, 1.08), Vector2(0.72, 0.54)]), 0.0, 0.36)
			_tube([Vector3(0.02, 1.36, 0), Vector3(0.02, 1.8, 0)], 0.028)
			_plate(PackedVector2Array([Vector2(0.02, 1.8), Vector2(-0.34, 1.7), Vector2(0.02, 1.58)]), 0.0, 0.05)
		"inferno":        # volcano: a cone breaking open
			_lathe(FOOT, 48, 6, 0.08)
			_lathe([[0.1, 0.0], [0.4, 0.06], [0.86, 0.2], [0.86, 0.28], [0.7, 0.34], [0.5, 0.62], [0.34, 0.92], [0.3, 1.02], [0.22, 1.02], [0.0, 0.8]], 48, 9, 0.05)
			_plate(PackedVector2Array([Vector2(-0.18, 0.98), Vector2(-0.3, 1.26), Vector2(-0.18, 1.42), Vector2(-0.12, 1.3), Vector2(0.02, 1.8), Vector2(0.12, 1.36), Vector2(0.2, 1.5), Vector2(0.3, 1.22), Vector2(0.18, 0.98)]), 0.0, 0.18)
			for b in [[-0.52, 1.36, 0.07], [0.54, 1.44, 0.08], [0.4, 1.78, 0.055]]:
				_ball(Vector3(b[0], b[1], 0), b[2])
		"pioneer":        # the new ground: a saw blade standing in a bowl, an axe head over it
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.32, 0.08], [0.62, 0.3], [0.7, 0.5], [0.7, 0.58], [0.0, 0.5]])
			_plate(_star(14, 0.56, 0.44, Vector2(0, 1.1)), 0.0, 0.08)
			_ball(Vector3(0, 1.1, 0), 0.15)
			_plate(_star(4, 0.2, 0.07, Vector2(0, 1.82)), 0.0, 0.08)
		"rapids":         # white water: three waves breaking over a wide dish, drops above
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.4, 0.07], [0.78, 0.26], [0.86, 0.42], [0.86, 0.5], [0.0, 0.44]], 48, 10, 0.04)
			for k in 3:
				var wave := PackedVector2Array()
				var x0: float = -0.78 + k * 0.42
				for i in 13:
					var a: float = i / 12.0
					wave.append(Vector2(x0 + 0.62 * a + 0.2 * sin(a * PI) * a, 0.48 + (0.72 - k * 0.1) * sin(a * PI) * (0.5 + 0.5 * a)))
				wave.append(Vector2(x0 + 0.5, 0.48))
				_plate(wave, 0.06 * k - 0.06, 0.07)
			for b in [[-0.3, 1.36, 0.075], [0.16, 1.56, 0.09], [0.56, 1.3, 0.06]]:
				_ball(Vector3(b[0], b[1], 0), b[2])
		"aurora":         # the northern lights: curtains of light rising from a slim chalice, a star over them
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.22, 0.1], [0.4, 0.36], [0.5, 0.56], [0.5, 0.64], [0.0, 0.56]])
			for k in 5:
				var x: float = (k - 2) * 0.24
				var tall: float = 0.62 - absf(k - 2) * 0.13
				_plate(PackedVector2Array([Vector2(x - 0.09, 0.6), Vector2(x - 0.12 + 0.05 * k, 0.6 + tall), Vector2(x + 0.02 * k, 0.72 + tall), Vector2(x + 0.09, 0.6)]), 0.03 * (k % 2), 0.05)
			_plate(_star(8, 0.24, 0.08, Vector2(0, 1.66)), 0.0, 0.1)
		"masters":        # the big one: a wheel with wings on a tall lidded foot
			_lathe([[0.7, -0.86], [0.7, -0.76], [0.5, -0.68], [0.2, -0.5], [0.12, -0.28], [0.2, -0.2], [0.2, -0.12], [0.12, -0.04], [0.12, 0.1], [0.3, 0.2], [0.3, 0.26], [0.0, 0.26]])
			_wheel(Vector2(0, 0.92), 0.62, 0.2)
			for s in [-1.0, 1.0]:
				for i in 4:
					var y := 1.3 - i * 0.2
					_plate(PackedVector2Array([Vector2(s * 0.62, y - 0.16), Vector2(s * (1.36 - i * 0.17), y + 0.22 - i * 0.03), Vector2(s * (1.26 - i * 0.17), y + 0.02 - i * 0.03), Vector2(s * 0.6, y - 0.3)]), 0.06, 0.07)
			_plate(_star(5, 0.2, 0.085, Vector2(0, 1.78)), 0.0, 0.1)

## A knobbly wheel standing upright, facing the camera.
func _wheel(c: Vector2, r: float, deep: float) -> void:
	var rim: Array = []
	for i in 33:
		var a := TAU * i / 32.0
		rim.append(Vector3(c.x + cos(a) * r * 0.86, c.y + sin(a) * r * 0.86, 0))
	_tube(rim, r * 0.14)
	for i in 16:
		var d := Vector2.from_angle(TAU * i / 16.0)
		var q := Vector2(-d.y, d.x)
		_plate(PackedVector2Array([c + d * r * 0.94 - q * r * 0.08, c + d * r * 1.1 - q * r * 0.06, c + d * r * 1.1 + q * r * 0.06, c + d * r * 0.94 + q * r * 0.08]), 0.0, deep)
	for i in 6:
		var d := Vector2.from_angle(PI * i / 6.0 + 0.2)
		_tube([Vector3(c.x - d.x * r * 0.8, c.y - d.y * r * 0.8, 0), Vector3(c.x + d.x * r * 0.8, c.y + d.y * r * 0.8, 0)], r * 0.028, 6)
	_ball(Vector3(c.x, c.y, 0), r * 0.18)

func _cups(only: String = "") -> void:
	var v := _studio(560, 640)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sh := Shader.new()       # a photo studio: dark room, bright softboxes: that is what makes metal look like metal
	sh.code = """shader_type sky;
void sky() {
	vec3 d = EYEDIR;
	float a = atan(d.x, d.z);
	float strip = smoothstep(0.24, 0.16, abs(abs(a) - 1.15)) * smoothstep(-0.5, -0.2, d.y);
	float back = smoothstep(0.35, 0.2, abs(abs(a) - 2.55)) * smoothstep(-0.6, 0.1, d.y);
	float top = smoothstep(0.55, 0.9, d.y);
	vec3 c = mix(vec3(0.05, 0.05, 0.07), vec3(0.34, 0.36, 0.42), smoothstep(-0.3, 1.0, d.y));
	c = mix(c, vec3(0.16, 0.12, 0.1), smoothstep(0.0, -0.5, d.y));
	COLOR = c + vec3(3.2) * strip + vec3(1.5, 1.55, 1.7) * back + vec3(1.8) * top;
}"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 155, 0)
	sun.light_energy = 0.9
	v.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 32.0
	v.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.95, -6.6), Vector3(0, 0.38, 0))
	cam.make_current()
	var metals := {"gold": Color(1.0, 0.68, 0.16), "silver": Color(0.82, 0.86, 0.92), "bronze": Color(0.84, 0.44, 0.2)}
	for c in Tracks.CUPS:
		if only != "" and only != str(c.id):
			continue
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st.set_smooth_group(0)
		_trophy(str(c.id))
		_st.index()
		_st.generate_normals()
		var mesh := _st.commit()
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st.set_smooth_group(-1)
		_lathe([[0.0, -1.26], [0.74, -1.26], [0.74, -1.2], [0.64, -1.14], [0.64, -0.86], [0.7, -0.82], [0.7, -0.77], [0.0, -0.77]], 8, 0, 0.0, Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3.ZERO))
		_st.generate_normals()
		var base := _st.commit()
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color("1a1116")
		wood.roughness = 0.25
		wood.metallic = 0.3
		wood.cull_mode = BaseMaterial3D.CULL_DISABLED
		for m in metals:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = metals[m]
			mat.metallic = 1.0
			mat.roughness = 0.2
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var both := Node3D.new()
			v.add_child(both)
			for pair in [[mesh, mat], [base, wood]]:
				var mi := MeshInstance3D.new()
				mi.mesh = pair[0]
				mi.material_override = pair[1]
				both.add_child(mi)
			both.rotation.y = 0.12
			var im: Image = await _shoot(v, 224, 256)
			_save(im, "cup_%s_%s" % [c.id, m], 0.88)
			both.queue_free()
			await process_frame
	v.queue_free()

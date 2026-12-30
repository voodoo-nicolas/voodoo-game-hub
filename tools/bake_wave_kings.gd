extends SceneTree

## Wave Kings's menu pictures, made with the game itself (self-made, no outside art): a photo of every course, the
## Landing's big one, a cut-out of every boat and driver, and the six trophies in gold, silver and bronze. Written as
## webp to <out_dir> (games/wave_kings/pics/). Run it again after a course, a boat or a cup changed its look:
##   godot --path . --rendering-method forward_plus --audio-driver Dummy --resolution 1280x720 --script res://tools/bake_wave_kings.gd -- <out_dir> <what> ...
## <what>: tracks[:<from>-<to>] | hero | boats | riders | cups[:<id>]. APPDATA on an empty folder, as for shot_wave_kings.gd.

const World = preload("res://scripts/games/wave_kings/wave_kings_world.gd")
const Eng = preload("res://scripts/games/wave_kings/wave_kings_engine.gd")
const Boats = preload("res://scripts/games/wave_kings/wave_kings_boats.gd")
const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")

## What each photo shows: [ramp / fall / rock / whirl / open, which one of them, the side the camera stands on, metres
## before the boat, metres beside it, camera height over the water (0.. low), trick (-1 none), how far into it].
const SHOTS := {
	"hero": ["ramp", 1, 1.0, 6.6, 5.6, 0.2, -1, 0.0],
	"mirror": ["ramp", 1, -1.0, 8.0, 5.0, 0.6, 0, 0.16], "pinewater": ["rock", 1, 1.0, 8.5, 4.5, 1.2, -1, 0.0],
	"coral": ["ramp", 0, 1.0, 8.0, 5.0, 0.4, 3, 0.2], "palmway": ["open", 0.42, -1.0, 8.5, 4.5, 1.1, -1, 0.0],
	"oldharbor": ["open", 0.06, 1.0, 8.5, 4.5, 1.0, -1, 0.0], "bridges": ["ramp", 1, -1.0, 8.0, 4.5, 0.5, -1, 0.0],
	"redgorge": ["fall", 1, 1.0, 9.0, 5.0, 0.2, -1, 0.0], "rattle": ["fall", 0, -1.0, 9.0, 4.0, 0.2, 0, 0.8],
	"gator": ["rock", 0, -1.0, 8.5, 4.5, 1.0, -1, 0.0], "mangrove": ["ramp", 1, 1.0, 8.0, 4.0, 0.5, -1, 0.0],
	"glaciergate": ["rock", 2, 1.0, 9.0, 5.0, 1.4, -1, 0.0], "icebreaker": ["fall", 1, -1.0, 9.0, 5.0, 0.3, 1, 0.8],
	"capethunder": ["open", 0.22, -1.0, 9.0, 5.0, 1.4, -1, 0.0], "oilrig": ["ramp", 0, 1.0, 8.5, 5.5, 0.4, -1, 0.0],
	"neondocks": ["ramp", 0, -1.0, 8.0, 4.5, 0.5, 0, 0.2], "midnight": ["open", 0.05, 1.0, 8.5, 4.5, 1.0, -1, 0.0],
	"school": ["ramp", 0, 1.0, 9.0, 5.5, 0.5, -1, 0.0],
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
				await _course(2, "hero", 1280, 720)
			"boats", "riders":
				await _wearables(p[0])
			"cups":
				await _cups(p[1] if p.size() > 1 else "")
	quit(0)

## The leader in the middle of it, the others behind; the race has run for a while, so every boat has its wake.
func _course(ti: int, name: String, w: int, h: int) -> void:
	var hero := name == "hero"
	var world = World.new()
	root.add_child(world)
	var e = Eng.new()
	e.setup(ti, 0, 1, false, 6, 11, {"types": ["speed", "hydro", "jet", "speed", "hydro", "jet"]})
	e.people_n = 0
	world.looks = {}
	for i in 6:
		world.looks[i] = {"boat": ["marlin", "bolt", "wasp", "shark", "skate", "bull"][i], "rider": "racer" if i % 2 == 0 else "comet", "col": Boats.GRID[[1, 5, 3, 2, 4, 0][i]]}
	world.load_race(e)
	var tr: Dictionary = e.track
	var n: int = tr.n
	var sh: Array = SHOTS[name.trim_prefix("track_")]
	var i0 := int(float(sh[1]) * float(tr.fin)) if str(sh[0]) == "open" else 0
	var at_d := 0.0
	var flies: bool = str(sh[0]) in ["ramp", "fall"]
	if str(sh[0]) != "open":
		var f: Dictionary = {"ramp": tr.ramps, "fall": tr.falls, "rock": tr.rocks, "whirl": tr.whirls}[str(sh[0])][int(sh[1])]
		i0 = int(f.i) + (17 if str(sh[0]) == "ramp" else (7 if str(sh[0]) == "fall" else -10))
		if str(sh[0]) != "fall":
			at_d = float(f.d)
		if str(sh[0]) == "rock":
			at_d += -5.5 * signf(float(f.d)) if float(f.d) != 0.0 else 5.5
	if hero:
		i0 += 7
	e.t = 6.0
	var spots := [[0, 0.0, 1.9 if not hero else 2.7], [-13, sh[2] * -4.6, 0.0], [-21, sh[2] * 3.4, 0.0], [-31, sh[2] * -2.0, 0.0], [-41, sh[2] * 4.0, 0.0], [-50, sh[2] * -4.4, 0.0]]
	# run up to the moment: the wakes want their last seconds
	for q in 64:
		e.t += 1.0 / 30.0
		for z in 6:
			var b = e.boat(z)
			var s := float(i0) + float(spots[z][0]) - 24.0 * (63 - q) / 30.0
			var i := posmod(int(floor(s)), n)
			var d := at_d * smoothstep(-60.0, -20.0, s - i0) + float(spots[z][1])
			var at := Tracks.at(tr, fposmod(s, float(n)), clampf(d, -float(tr.hw[i]) + 2.0, float(tr.hw[i]) - 2.0))
			b.idx = i
			b.s = fposmod(s, float(n))
			b.d = d
			b.pos = Vector2(at.x, at.z)
			b.a = (tr.dir[i] as Vector2).angle() + [0.0, 0.05, -0.04, 0.03, -0.05, 0.04][z]
			b.f = 24.0
			b.vel = Vector2.from_angle(b.a) * 24.0
			b.sea_y = e.water(at.x, at.z, b.s)
			b.air = z == 0 and flies and s > i0 - (13.0 + (7.0 if hero else 0.0) if str(sh[0]) == "ramp" else 6.0)
			b.y = b.sea_y + (float(spots[z][2]) * sin(clampf((s - i0 + 16.0) / 32.0, 0.0, 1.0) * PI) if b.air else 0.05)
			b.air_t = 0.6
			b.in_gas = true
			b.trim = 0.4
			b.pitch = 0.16 if b.air else 0.09
			if z == 0 and b.air and int(sh[6]) >= 0 and q == 63:
				b.trick = int(sh[6])
				b.trick_t = float(sh[7])
				b.trick_dir = -float(sh[2])
		world.update(1.0 / 30.0)
	var cam := Camera3D.new()
	world.add_child(cam)
	var lead := Vector3(e.boat(0).pos.x, e.boat(0).y, e.boat(0).pos.y)
	var side: Vector2 = tr.right[posmod(i0, n)]
	var on: Vector2 = tr.dir[posmod(i0, n)]
	var eye := lead + Vector3(on.x, 0, on.y) * float(sh[3]) + Vector3(side.x, 0, side.y) * float(sh[2]) * float(sh[4])
	eye.y = e.water(eye.x, eye.z, float(posmod(i0 + 8, n))) + 1.9 + float(sh[5]) * 1.3
	eye.y = maxf(eye.y, lead.y + (1.7 if not hero else 0.5) + float(sh[5]))
	cam.global_position = eye
	var aim := lead + Vector3(on.x, 0, on.y) * -2.0 + Vector3(0, 0.6 if not hero else 1.7, 0)
	cam.look_at(aim)
	cam.fov = 52.0
	cam.far = 1600.0
	world.sea.still(cam)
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
	w.preview("marlin", Boats.GRID[1], {})
	w._env.background_mode = Environment.BG_CLEAR_COLOR
	w._env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	w._env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w._env.ambient_light_energy = 0.8
	w._env.glow_enabled = false
	for c in w.find_children("*", "MeshInstance3D", true, false):
		if not w._preview.is_ancestor_of(c):
			c.visible = false
	var cam: Camera3D = v.get_camera_3d()
	var all: Array = Boats.BOATS if kind == "boats" else Boats.RIDERS
	for i in all.size():
		var id := str(all[i].id)
		if kind == "boats":
			w.preview(id, Boats.GRID[[5, 1, 0, 2, 0, 2, 4, 3][i % 8]], {})
			cam.fov = 30.0
			cam.look_at_from_position(Vector3(-9.0, 3.4, -6.0), Vector3(0, 0.55, 0))
		else:
			w.preview("marlin", Boats.GRID[[5, 1, 3, 0, 2, 4][i % 6]], {"rider": id})
			for c in w._preview.find_children("*", "GeometryInstance3D", true, false):      # only the driver
				c.visible = w._preview.pilot.is_ancestor_of(c)
			var at: Vector3 = w._preview.pilot.global_position + Vector3(0, 0.6, 0)
			cam.fov = 15.0
			cam.look_at_from_position(at + Vector3(-2.4, 1.0, -5.4), at)
		w._preview.rotation.y = 0.0
		w._preview.pilot.visible = kind == "riders"
		if w._preview.shadow != null:
			w._preview.shadow.visible = false
		var im: Image = await _shoot(v, 288, 200)
		if kind == "riders":      # a portrait: down to the waist (nobody sees legs in a boat)
			im = im.get_region(Rect2i(30, 0, 228, 158))
			im.resize(288, 200, Image.INTERPOLATE_LANCZOS)
		_save(im, ("boat_" if kind == "boats" else "rider_") + id, 0.86)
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
		"lakeside":       # reeds standing out of a round bowl
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.3, 0.08], [0.6, 0.34], [0.7, 0.62], [0.74, 0.72], [0.62, 0.72], [0.0, 0.56]])
			_handles(0.62, 0.16, 0.34, 0.055, 0.68, 0.46)
			for q in [[-0.3, 1.24, -0.12], [-0.08, 1.6, 0.02], [0.16, 1.38, 0.08], [0.36, 1.12, 0.16]]:
				_tube([Vector3(q[0] * 0.6, 0.6, 0), Vector3(q[0] * 0.9, 0.95, 0), Vector3(q[0] + q[2], q[1], 0)], 0.028, 8)
				_lathe([[0.0, -0.17], [0.07, -0.13], [0.08, 0.0], [0.07, 0.13], [0.0, 0.17]], 16, 0, 0.0, Transform3D(Basis(Vector3(0, 0, 1), -float(q[2]) * 0.8), Vector3(q[0] + q[2], q[1] + 0.1, 0)))
		"harbor":         # an anchor on a dish
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.4, 0.06], [0.8, 0.26], [0.88, 0.42], [0.88, 0.5], [0.0, 0.46]])
			_tube([Vector3(0, 0.5, 0), Vector3(0, 1.52, 0)], 0.075)
			_tube([Vector3(-0.34, 1.32, 0), Vector3(0.34, 1.32, 0)], 0.055)
			_ball(Vector3(-0.36, 1.32, 0), 0.08)
			_ball(Vector3(0.36, 1.32, 0), 0.08)
			var ring: Array = []
			for i in 21:
				ring.append(Vector3(sin(TAU * i / 20.0) * 0.15, 1.68 + cos(TAU * i / 20.0) * 0.15, 0))
			_tube(ring, 0.045)
			var arms: Array = []
			for i in 21:
				var a := PI * (1.12 + 0.76 * i / 20.0)
				arms.append(Vector3(cos(a) * 0.62, 1.18 + sin(a) * 0.58, 0))
			_tube(arms, 0.075)
			for s in [-1.0, 1.0]:
				_plate(PackedVector2Array([Vector2(s * 0.42, 0.92), Vector2(s * 0.66, 1.24), Vector2(s * 0.78, 0.86)]), 0.0, 0.12)
		"rapids":         # white water: three waves breaking over a wide dish, drops above
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.4, 0.07], [0.78, 0.26], [0.86, 0.42], [0.86, 0.5], [0.0, 0.44]], 48, 10, 0.04)
			for k in 3:
				var wave := PackedVector2Array()
				var big: float = [0.95, 1.25, 1.6][k]
				for q in [[0.0, 0.0], [0.08, 0.26], [0.24, 0.5], [0.46, 0.63], [0.66, 0.6], [0.78, 0.46], [0.77, 0.32], [0.68, 0.42], [0.56, 0.42], [0.47, 0.3], [0.48, 0.14], [0.6, 0.0]]:
					wave.append(Vector2([-0.86, -0.56, -0.24][k] + q[0] * big * 0.72, 0.46 + q[1] * big))
				_plate(wave, 0.1 * (1 - k), 0.09)
		"storm":          # a cloud over a cup, lightning going into it
			_lathe(FOOT, 48, 6, 0.08)
			_lathe([[0.1, 0.0], [0.34, 0.1], [0.56, 0.36], [0.6, 0.62], [0.66, 0.7], [0.54, 0.7], [0.0, 0.5]], 48, 8, 0.05)
			for b in [[-0.42, 1.52, 0.2], [-0.14, 1.66, 0.28], [0.2, 1.62, 0.25], [0.46, 1.5, 0.18], [0.02, 1.48, 0.2]]:
				_ball(Vector3(b[0], b[1], 0), b[2])
			_plate(PackedVector2Array([Vector2(0.1, 1.44), Vector2(-0.22, 0.98), Vector2(-0.02, 0.98), Vector2(-0.14, 0.56), Vector2(0.26, 1.1), Vector2(0.06, 1.1), Vector2(0.28, 1.44)]), 0.0, 0.12)
		"night":          # a crescent and a star over a slim chalice
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.22, 0.1], [0.44, 0.36], [0.54, 0.6], [0.56, 0.68], [0.46, 0.68], [0.0, 0.5]])
			var moon := PackedVector2Array()
			for i in 25:
				moon.append(Vector2(0, 1.32) + Vector2.from_angle(0.54 + lerpf(0.902, TAU - 0.902, i / 24.0)) * 0.5)
			for i in range(1, 24):
				moon.append(Vector2(0.2, 1.44) + Vector2.from_angle(0.54 + lerpf(TAU - 1.378, 1.378, i / 24.0)) * 0.4)
			_plate(moon, 0.0, 0.14)
			_tube([Vector3(0.05, 0.55, 0), Vector3(0.03, 0.9, 0)], 0.05)
			_tube([Vector3(0.24, 1.2, 0.02), Vector3(0.24, 1.44, 0.02)], 0.025)
			_plate(_star(5, 0.21, 0.09, Vector2(0.24, 1.44)), 0.04, 0.12)
		"kings":          # the big one: a crown on a wave, on a tall foot
			_lathe([[0.7, -0.86], [0.7, -0.76], [0.5, -0.68], [0.2, -0.5], [0.12, -0.28], [0.2, -0.2], [0.2, -0.12], [0.12, -0.04], [0.12, 0.1], [0.4, 0.24], [0.74, 0.34], [0.8, 0.44], [0.0, 0.4]])
			_lathe([[0.62, 0.44], [0.66, 0.5], [0.66, 0.64], [0.6, 0.7], [0.0, 0.7]])
			for i in 8:
				var a := TAU * i / 8.0 + 0.2
				var at := Vector3(sin(a), 0, cos(a))
				_lathe([[0.17, 0.66], [0.12, 0.92], [0.05, 1.2], [0.0, 1.24]], 12, 0, 0.0, Transform3D(Basis(Vector3(cos(a), 0, -sin(a)), 0.16), at * 0.55))
				_ball(at * 0.76 + Vector3(0, 1.3, 0), 0.085)
			_lathe([[0.5, 0.7], [0.46, 1.0], [0.3, 1.24], [0.0, 1.34]], 32, 8, 0.06)
			_ball(Vector3(0, 1.46, 0), 0.14)
			_plate(PackedVector2Array([Vector2(-0.05, 1.56), Vector2(-0.05, 1.68), Vector2(-0.16, 1.68), Vector2(-0.16, 1.78), Vector2(-0.05, 1.78), Vector2(-0.05, 1.92), Vector2(0.05, 1.92), Vector2(0.05, 1.78), Vector2(0.16, 1.78), Vector2(0.16, 1.68), Vector2(0.05, 1.68), Vector2(0.05, 1.56)]), 0.0, 0.09)
			_handles(0.6, 0.3, 0.42, 0.07, 0.78, 0.62)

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

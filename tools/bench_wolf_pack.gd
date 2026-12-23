extends SceneTree

## Stonewater frame-time bench (2026-12-22): the open world at three fixed spots (a meadow by the home den, dense
## forest in the Westwood, the Snowpeaks), standing 3 s then a straight 10 s run, per display setting.
##   godot --path . --rendering-method forward_plus --resolution 1280x720 --script res://tools/bench_wolf_pack.gd -- <out_dir> [settings] [tag]
## settings = "1:1,0:0" (quality index : view distance index, see world.QUALITY / VIEW_DIST; "auto" = world.auto_gfx()).
## Needs a window (no --headless), not minimised. Saves nothing: the world is started with an empty setup (as
## tools/shot_wolf_action.gd does) and the hunt save is removed afterwards. Prints one BENCH line per spot and
## setting, writes them to <out_dir>/bench_<tag>.json and a picture of each spot to <out_dir>/<tag>_<setting>_<spot>.png.

const STAND_S := 3.0
const RUN_S := 10.0
const RUN_SPEED := 600.0     # world px a second (about 9.4 m/s)

var game: Control

func _initialize() -> void:
	_run()

func _world(g, n: int) -> void:
	g.setup = {}          # an empty setup is never saved
	g.world_n = n
	g._build_world({"kind": "world"})
	g._begin()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

static func _median(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return float(s[s.size() / 2])

static func _pct(a: Array, p: float) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return float(s[mini(s.size() - 1, int(floor(float(s.size()) * p)))])

## The three spots: [name, start (world px), run direction].
func _spots() -> Array:
	var e = game.engine
	var t = e.terrain
	var k: float = e.map_k
	var out: Array = []
	# 1. A meadow by the home den: the nearest open, dry, level ground on a ring round the den.
	var den: Vector2 = e.den
	var best := den + Vector2(1500, 900)
	var bs := 1e9
	for ring in [1400.0, 2000.0, 2600.0]:
		for i in 16:
			var p: Vector2 = den + Vector2.from_angle(TAU * float(i) / 16.0) * float(ring)
			var sc := 0.0
			for j in 11:
				var q: Vector2 = p + Vector2(1, 0.2).normalized() * RUN_SPEED * float(j)
				sc += float(t.forest_at(q)) + float(t.water_at(q)) * 4.0 + float(t.slope_at(q)) * 10.0
			if sc < bs - 0.001:
				bs = sc
				best = p
	out.append(["meadow", best, Vector2(1, 0.2).normalized()])
	# 2. Dense forest in the Westwood: the line of 10 s running south with the most forest on it.
	var rg: Dictionary = e.region("west")
	var r: Rect2 = rg.rect if not rg.is_empty() else Rect2(Vector2.ZERO, t.world * 0.25)
	best = r.get_center()
	bs = -1.0
	var y := r.position.y + 1500.0
	while y < r.end.y - RUN_SPEED * RUN_S - 1500.0:
		var x := r.position.x + 1500.0
		while x < r.end.x - 1500.0:
			var sc2 := 0.0
			for j in 11:
				var q2 := Vector2(x, y + RUN_SPEED * float(j))
				sc2 += float(t.forest_at(q2)) - float(t.water_at(q2)) * 4.0 - float(t.slope_at(q2)) * 6.0
			if sc2 > bs + 0.001:
				bs = sc2
				best = Vector2(x, y)
			x += 600.0
		y += 600.0
	out.append(["forest", best, Vector2(0, 1)])
	# 3. The Snowpeaks (the shot tool's "@north" spot), running toward the peaks.
	var np: Vector2 = t.dry_spot(Vector2(5900, 1500) * k)
	out.append(["snow", np, Vector2(-800, -3000).normalized()])
	# Extra (only with the trial switch only=farm): Millbrook farm, running at the fields.
	for pl in e.places:
		if str(pl.id) == "site_farm":
			var fp: Vector2 = t.dry_spot((pl.p as Vector2) + Vector2(2600, 3400))
			out.append(["farm", fp, ((pl.p as Vector2) - fp).normalized()])
	return out

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://wolf_bench"
	var sets: PackedStringArray = (args[1] if args.size() > 1 else "1:1,0:0").split(",")
	var tag: String = args[2] if args.size() > 2 else "run"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var had_save := FileAccess.file_exists("user://wolf_pack_save.json")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _wait(3)
	set_meta("intro_left_wolf_pack", Time.get_ticks_msec() + 100000000)   # no intro film
	change_scene_to_file("res://scenes/games/wolf_pack/wolf_pack.tscn")
	await _wait(25)
	game = current_scene
	await _wait(10)
	game.view_i = 0
	game.zoom_i = 2
	game.home.play_now(_world.bind(game, 2))
	await _wait(20)
	var e = game.engine
	for rg in e.regions:
		e.open_region(rg.id)
	print("BENCH gpu=", RenderingServer.get_video_adapter_name(), " method=", RenderingServer.get_current_rendering_method(), " window=", DisplayServer.window_get_size())
	var vp: Viewport = game.world.get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var spots: Array = _spots()
	var rows: Array = []
	for st in sets:
		var q := 1
		var d := 1
		if st == "auto":
			var au: Dictionary = game.world.auto_gfx() if game.world.has_method("auto_gfx") else {}
			q = int(au.get("quality", 1))
			d = int(au.get("view", 1))
		else:
			var qd: PackedStringArray = st.split(":")
			q = int(qd[0])
			d = int(qd[1]) if qd.size() > 1 else 1
		game.gfx_q = q
		game.view_d = d
		game._apply_gfx()
		# Trials: "0:0:near=22;adj=0;only=forest" changes one thing for this setting only (nothing is saved).
		var only := ""
		var diag := false
		var tw: PackedStringArray = st.split(":")
		if tw.size() > 2:
			var w = game.world
			var redo := false
			for kv in tw[2].split(";"):
				var k: String = kv.get_slice("=", 0)
				var v: String = kv.get_slice("=", 1)
				match k:
					"near":
						w.tree_near = float(v)
						redo = true
					"grass":
						w.vis_near = float(v)
						redo = true
					"cover":
						w.cover_k = float(v)
						redo = true
					"adj":
						w.env.adjustment_enabled = v != "0"
					"fxaa":
						w.get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if v != "0" else Viewport.SCREEN_SPACE_AA_DISABLED
					"scale":
						w.get_viewport().scaling_3d_scale = float(v)
					"shadow":
						w.sun.shadow_enabled = v != "0"
					"only":
						only = v
					"diag":
						diag = true
			if redo:
				w._restream()
		for sp in spots:
			if (only != "" and str(sp[0]) != only) or (only == "" and str(sp[0]) == "farm"):
				continue
			var at: Vector2 = sp[1]
			var dir: Vector2 = sp[2]
			_hold(at, dir)
			game.world.snap()
			await _wait(30)     # the jump builds everything round the spot at once; let it settle
			if diag:
				_diag(game.world)
			var res := {"set": st, "q": q, "d": d, "spot": sp[0]}
			for phase in ["stand", "run"]:
				var ft: Array = []
				var dc: Array = []
				var pr: Array = []
				var cpu: Array = []
				var gpu: Array = []
				var t0 := Time.get_ticks_usec()
				var last := t0
				var dur: float = STAND_S if phase == "stand" else RUN_S
				while true:
					var el: float = float(Time.get_ticks_usec() - t0) / 1e6
					if el >= dur:
						break
					_hold(at + dir * (RUN_SPEED * el if phase == "run" else 0.0), dir, phase == "run")
					await process_frame
					var now := Time.get_ticks_usec()
					ft.append(float(now - last) / 1000.0)
					last = now
					dc.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
					pr.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
					cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu())
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))
				res[phase] = {"frames": ft.size(), "med_ms": snappedf(_median(ft), 0.1), "p95_ms": snappedf(_pct(ft, 0.95), 0.1),
					"draws": int(_median(dc)), "prims": int(_median(pr)), "rcpu_ms": snappedf(_median(cpu), 0.1), "rgpu_ms": snappedf(_median(gpu), 0.1)}
				if phase == "stand":
					game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%s_%s.png" % [tag, st.replace(":", "-").replace(";", "_").replace("=", ""), sp[0]]))
			rows.append(res)
			print("BENCH ", tag, " set=", st, " (", game.world.QUALITY[q][0], " / ", game.world.VIEW_DIST[d][0], ") ", sp[0],
				" | stand med ", res.stand.med_ms, " p95 ", res.stand.p95_ms, " ms, draws ", res.stand.draws, " prims ", res.stand.prims, " gpu ", res.stand.rgpu_ms, " cpu ", res.stand.rcpu_ms,
				" | run med ", res.run.med_ms, " p95 ", res.run.p95_ms, " ms, draws ", res.run.draws, " prims ", res.run.prims, " gpu ", res.run.rgpu_ms, " cpu ", res.run.rcpu_ms)
	var f := FileAccess.open(out_dir.path_join("bench_%s.json" % tag), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rows, "\t"))
		f.close()
	game.started = false
	if not had_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://wolf_pack_save.json"))
	quit()

## Puts the wolf at p facing dir, by day in clear weather (every run measures the same thing).
func _hold(p: Vector2, dir: Vector2, moving: bool = false) -> void:
	var e = game.engine
	e.hero.p = p
	e.hero.face = dir
	e.hero.v = dir * (RUN_SPEED if moving else 0.0)
	e.clock = 0.3
	if e.wild != null:
		if str(e.wild.wx) != "clear":
			e.wild.set_weather("clear", [])
		e.wild.wx_t = 9999.0
	if game.world != null and not moving:
		game.world.cam_yaw = atan2(dir.x, dir.y)

## What the world holds round the wolf, by kind: triangles (all instances, in view or not), biggest first.
func _diag(world: Node) -> void:
	var by := {}
	var tris_of := {}
	for n in world.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		var count := 1
		if g is MultiMeshInstance3D:
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
			if mm == null:
				continue
			mesh = mm.mesh
			count = mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
		elif g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		if mesh == null:
			continue
		var id := mesh.get_instance_id()
		if not tris_of.has(id):
			var tr := 0
			for si in mesh.get_surface_count():
				var a: Array = mesh.surface_get_arrays(si)
				var ix = a[Mesh.ARRAY_INDEX]
				tr += (ix.size() if ix != null and ix.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			tris_of[id] = tr
		var per: int = tris_of[id]
		var key := "%s %s per=%d range=%d..%d shadow=%d" % [g.get_class(), mesh.get_class(), per if g is MultiMeshInstance3D else (per / 500) * 500, int(g.visibility_range_begin), int(g.visibility_range_end), g.cast_shadow]
		if not by.has(key):
			by[key] = [0, 0, 0]
		by[key][0] += per * count
		by[key][1] += count
		by[key][2] += 1
	var keys: Array = by.keys()
	keys.sort_custom(func(a, b): return by[a][0] > by[b][0])
	for i in mini(keys.size(), 28):
		print("DIAG tris=%d instances=%d nodes=%d | %s" % [by[keys[i]][0], by[keys[i]][1], by[keys[i]][2], keys[i]])

extends SceneTree

## Pictures of Beached (id beached2) and what a frame costs; started by tools/look_beached2.py (hidden desktop,
## no sound, throwaway user:// folder: it starts a new island and so DELETES user://beached2_save.json).
##   -- <out_dir> <views, comma separated> [quality 0..2]
## views: see VIEWS; "bench" = frame times per picture quality from three spots.

const VIEWS := {      # name: [hour, weather, castaway spot, yaw, pitch, distance, built things]
	"camp": [10.0, "clear", Vector2(0, 200), 0.0, 0.34, 9.0, false],
	"back": [10.0, "clear", Vector2(0, -100), 3.1, 0.22, 9.0, false],
	"west": [15.0, "clear", Vector2(-900, 100), 0.9, 0.3, 11.0, false],
	"east": [10.0, "clear", Vector2(1100, 150), -0.9, 0.3, 11.0, false],
	"jungle": [10.0, "clear", Vector2(100, -600), 0.0, 0.25, 10.0, false],
	"shore": [10.0, "clear", Vector2(-300, 520), 0.5, 0.12, 7.0, false],
	"sea": [16.0, "clear", Vector2(300, 480), 2.6, 0.16, 7.0, false],
	"top": [10.0, "clear", Vector2(0, 0), 0.0, 1.2, 16.0, false],
	"built": [10.0, "clear", Vector2(-120, 160), 0.15, 0.3, 11.0, true],
	"dusk": [18.3, "clear", Vector2(-200, 300), 0.3, 0.2, 10.0, true],
	"night": [21.5, "clear", Vector2(-120, 200), 0.2, 0.25, 9.0, true],
	"storm": [13.0, "storm", Vector2(-200, 300), 0.3, 0.3, 10.0, false],
	"her": [10.0, "clear", Vector2(120, 260), 0.35, 0.12, 4.5, false],
	"skull": [21.5, "clear", Vector2(-120, 200), 0.2, 0.25, 9.0, true],
	"shelter": [10.0, "clear", Vector2(-520, 120), -0.5, 0.25, 6.0, true],
	"bed": [10.0, "clear", Vector2(-469, 161), 0.3, 0.55, 5.0, false],      # asleep on the frond bed
	"sleep_h": [10.0, "clear", Vector2(-372, -394), 0.3, 0.45, 5.0, false],      # asleep in the hammock
	"palms": [15.0, "clear", Vector2(700, 0), 0.4, 0.5, 13.0, false],
	"island": [10.0, "clear", Vector2(0, 0), 0.0, 0.0, 0.0, false],
}
const BUILT := ["campfire", "crafting_stump", "hammock", "frond_shelter", "rain_catcher", "sos_flag", "garden_plot", "drying_rack"]

var out_dir := ""
var game: Control
var t0 := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("LOOK needs <out_dir> <views>")
		quit(1)
		return
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this user folder is signed in")
		quit(1)
		return
	out_dir = args[0]
	t0 = Time.get_ticks_msec()
	_run(args[1].split(","), int(args[2]) if args.size() > 2 else 0)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await _wait(3)
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.92)
	print("LOOK shot %s at %.1f s" % [name, (Time.get_ticks_msec() - t0) / 1000.0])

func _hour(h: float) -> void:
	var e = game.engine
	game.clock_offset += e.next_hour(h) - e.t
	game.catch_up(false)
	game._close_panel()
	e.bars = {"hp": 95.0, "food": 80.0, "water": 75.0, "energy": 90.0}

func _run(views: PackedStringArray, q: int) -> void:
	await _wait(3)
	set_meta("intro_left_beached2", Time.get_ticks_msec() + 3600000)
	change_scene_to_file("res://scenes/games/beached2/beached2.tscn")
	await _wait(12)
	game = current_scene
	game.auto_pause = false
	if game.get("cloud") != null and game.cloud:
		game.cloud.queue_free()
		game.cloud = null
	var t := Time.get_ticks_msec()
	game.home.start_mode(game.home.cfg["modes"][0])      # past the Landing, like a player
	await _wait(6)
	var np = game.get_node_or_null("NamePicker")
	if np:
		np.queue_free()
	game._start_island("Robin", "female5")
	await _wait(8)
	print("LOOK island ready after %.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	game._drop_load_cover()
	var w = game.world
	w.auto_quality = false
	w._set_quality(q)
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	var e = game.engine
	e.hemisphere = "south"
	e.tut = -1
	e.quest = ""
	e.weather_auto = false
	game.after_change()
	game._apply_tut()
	for v in views:
		if v in ["bench", "bench2"]:
			await _bench(v == "bench2")
			continue
		if v == "parts":
			await _parts()
			continue
		if v == "fixed":
			await _fixed()
			continue
		if not VIEWS.has(v):
			print("LOOK no view called ", v)
			continue
		var s: Array = VIEWS[v]
		_hour(float(s[0]))
		e.weather = str(s[1])
		for id in BUILT:
			if s[6] and not e.structures.has(id):
				e.structures[id] = {"built": e.t, "fuel_until": e.t + 60 * 3600.0}
			elif not s[6]:
				e.structures.erase(id)
		if s[6]:
			e.structures["campfire"]["fuel_until"] = e.t + 20 * 3600.0
		game.voodoo_on = v == "skull"
		w.sync()
		w.castaway.position = s[2]
		w.cam_free = v == "island"
		w.cam_yaw = float(s[3])
		w.cam_pitch = float(s[4])
		w.cam_dist = float(s[5])
		w._cam_foc = Vector3.INF
		e.sleep = {}
		e.structures.erase("frond_bed")
		if v in ["bed", "sleep_h"]:
			var b := "frond_bed" if v == "bed" else "hammock"
			e.structures[b] = {"built": e.t}
			e.sleep = {"kind": "sleep", "bed": b, "start": e.t, "until": e.t + 3 * 3600.0}
			game.after_change()
		if v == "island":
			w.cam.position = Vector3(0, 34, 40)
			w.cam.look_at(Vector3(0, 0, -5))
		await _wait(30 if str(s[1]) == "storm" or s[6] else 14)
		e.weather = str(s[1])
		await _wait(6)
		await _shot(v)
		print("LOOK %s: quality %d, light sand %s" % [v, w.quality, w._sand_mat.shader.code.contains("#define LITE")])
	print("LOOK done")
	quit()

## What a frame costs the graphics chip, measured against a fixed load drawn right before it: the chip's speed drifts by
## half and more within a minute (heat), so plain milliseconds from two runs cannot be compared, the ratio can.
func _bench(light_only := false) -> void:
	var w = game.world
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_hour(10.0)
	game.engine.weather = "clear"
	w.cam_free = false
	var cl := CanvasLayer.new()
	cl.layer = 100
	var ref := ColorRect.new()
	ref.size = Vector2(1280, 720)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item; void fragment() { float v = UV.x; for (int i = 0; i < 40; i++) { v = fract(sin(v * 12.9 + UV.y) * 43.7); } COLOR = vec4(vec3(v), 1.0); }"
	ref.material = m
	cl.add_child(ref)
	root.add_child(cl)
	for q in ([2] if light_only else [0, 2]):
		w._set_quality(q)
		for v in ["camp", "jungle", "shore"]:
			var s: Array = VIEWS[v]
			w.castaway.position = s[2]
			w.cam_yaw = float(s[3])
			w.cam_pitch = float(s[4])
			w.cam_dist = float(s[5])
			w._cam_foc = Vector3.INF
			var ratio: Array = []
			var ms: Array = []
			for r in 5:
				w.root.visible = false
				cl.visible = true
				var base := await _quick(vp)
				w.root.visible = true
				cl.visible = false
				var cost := await _quick(vp)
				ratio.append(cost / maxf(base, 0.1))
				ms.append(cost)
			ratio.sort()
			ms.sort()
			print("LOOK bench q%d %s: %.2f times the reference (%.2f to %.2f), %.0f ms, %d draw calls, %dk triangles" % [q, v, ratio[2], ratio[0], ratio[4], ms[2],
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	cl.queue_free()

func _quick(vp: RID) -> float:
	await _wait(4)
	var g: Array = []
	for i in 5:
		await process_frame
		g.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	g.sort()
	return g[2]

## What each part of the picture costs on the lightest level: the frame without it, against the whole frame.
func _parts() -> void:
	var w = game.world
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_hour(10.0)
	game.engine.weather = "clear"
	w.cam_free = false
	w._set_quality(2)
	var s: Array = VIEWS["camp"]
	w.castaway.position = s[2]
	w.cam_yaw = float(s[3])
	w.cam_pitch = float(s[4])
	w.cam_dist = float(s[5])
	w._cam_foc = Vector3.INF
	var groups := {"sea": [w.water], "sky": [w._dome], "her": w.castaway.find_children("*", "Node3D", false, false), "sand": [], "palms": [], "bushes": [], "rocks": [], "things": []}
	for c in w.root.get_children():
		if not (c is Node3D) or not c.visible or c is Light3D or c is Camera3D or c in [w.water, w._dome]:
			continue
		var mi = c.get_child(0) if c.get_child_count() > 0 else null
		if c is MeshInstance3D and c.material_override == w._sand_mat:
			groups["sand"].append(c)
		elif c is MultiMeshInstance3D:
			groups["bushes"].append(c)
		elif mi is MeshInstance3D and mi.mesh and mi.mesh.get_aabb().size.y > 5.0 and mi.mesh.get_surface_count() == 2:
			groups["palms"].append(c)
		elif mi is MeshInstance3D and mi.material_override == w.land.rock_material():
			groups["rocks"].append(c)
		else:
			groups["things"].append(c)
	# each part against the whole frame drawn right before it, three times: the share it costs (the chip's speed drifts)
	for g in groups:
		var share: Array = []
		for r in 3:
			var whole := await _quick(vp)
			var was: Array = []
			for n in groups[g]:
				was.append(n.visible)
				n.visible = false
			share.append(100.0 * (1.0 - await _quick(vp) / whole))
			for i in groups[g].size():
				groups[g][i].visible = was[i]
		share.sort()
		print("LOOK parts: %s = %.0f %% of the frame (%.0f to %.0f), %d nodes" % [g, share[1], share[0], share[2], groups[g].size()])

func _gpu(vp: RID) -> float:
	await _wait(5)
	var gpu: Array = []
	for i in 11:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	gpu.sort()
	return gpu[5]

## What the frame costs before anything stands in it: the picture's own settings, switched off one after another.
func _fixed() -> void:
	var w = game.world
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_hour(10.0)
	w._set_quality(2)
	print("LOOK fixed, whole frame: %.1f" % await _gpu(vp))
	var env: Environment = w.env
	env.adjustment_enabled = false
	print("LOOK fixed, no colour adjustment: %.1f" % await _gpu(vp))
	env.fog_enabled = false
	print("LOOK fixed, + no fog: %.1f" % await _gpu(vp))
	root.scaling_3d_scale = 1.0
	print("LOOK fixed, + full size: %.1f" % await _gpu(vp))
	root.scaling_3d_scale = 0.5
	print("LOOK fixed, + half size: %.1f" % await _gpu(vp))
	root.scaling_3d_scale = 0.7
	w.root.visible = false
	print("LOOK fixed, + nothing in the 3D view: %.1f" % await _gpu(vp))
	root.disable_3d = true
	print("LOOK fixed, + no 3D view at all: %.1f" % await _gpu(vp))
	game.visible = false
	for c in game.get_children():
		if c is CanvasLayer:
			c.visible = false
	print("LOOK fixed, + no menus: %.1f" % await _gpu(vp))
	for c in root.get_children():
		if c != game:
			print("LOOK also running: ", c.name, " ", c.get_class())

extends SceneTree

## Turned (3D): a test bench for the building kit, the materials and the people (needs a window, not --headless).
##   godot --path . --audio-driver Dummy --rendering-method forward_plus --resolution 1280x720 \
##     --script res://tools/turned2_bench.gd -- <out_dir> <level 0-3> [what: area:<id>[:<shots>] people props cards all]

const Build = preload("res://scripts/games/turned2/turned2_mesh.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const Kit = preload("res://scripts/games/turned2/turned2_kit.gd")
const Look = preload("res://scripts/games/turned2/turned2_look.gd")
const Person = preload("res://scripts/games/turned2/turned2_person.gd")
const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const Rooms = preload("res://scripts/games/turned2/turned2_rooms.gd")
const Town = preload("res://scripts/games/turned2/turned2_town.gd")
const Plans = preload("res://scripts/games/turned2/turned2_plans.gd")

var out := ""
var level := 1
var view: SubViewport
var cam: Camera3D
var look: Look
var mats: Mats
var stage: Node3D

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	level = int(a[1]) if a.size() > 1 else 1
	var what: Array = Array(a.slice(2)) if a.size() > 2 else ["street"]
	DirAccess.make_dir_recursive_absolute(out)
	_run(what)

func _run(what: Array) -> void:
	await process_frame
	var t := Time.get_ticks_msec()
	mats = Mats.new()
	mats.setup(level, Mats.load_arrays(Mats.size_for(level)))
	print("textures ", Time.get_ticks_msec() - t, " ms")
	view = SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	Look.setup_view(view, level)
	view.scaling_3d_scale = 1.0
	root.add_child(view)
	cam = Camera3D.new()
	cam.fov = 58
	view.add_child(cam)
	look = Look.new()
	view.add_child(look)
	look.build(level, mats)
	for w in what:
		if stage:
			stage.free()
		stage = Node3D.new()
		view.add_child(stage)
		if str(w).begins_with("area:"):
			await _area(str(w).substr(5))
		else:
			await call("_" + str(w))
	quit()

## A place of the game, from the spots a player would stand in. "area:<id>[:<shot numbers>]"
const SHOTS := {
	"priest_house": [["in", Vector3(3.4, 1.62, 4.7), Vector3(3.0, 1.1, 1.0), 72], ["west", Vector3(5.6, 1.6, 3.9), Vector3(0.6, 1.0, 2.6), 72], ["bed", Vector3(1.2, 1.6, 2.4), Vector3(6.0, 0.9, 1.2), 72],
		["table", Vector3(3.2, 1.45, 3.3), Vector3(2.4, 0.7, 2.1), 50], ["wall", Vector3(3.4, 1.5, 3.0), Vector3(6.4, 1.4, 3.7), 60], ["door", Vector3(3.6, 1.6, 1.6), Vector3(3.1, 1.2, 5.2), 66], ["roof", Vector3(4.4, 1.3, 3.6), Vector3(4.2, 2.3, 1.6), 60]],
	"greenhouse": [["in", Vector3(3.5, 1.62, 0.9), Vector3(3.5, 1.4, 9.0), 72], ["mid", Vector3(3.5, 1.62, 6.4), Vector3(3.4, 0.6, 12.0), 66], ["him", Vector3(4.6, 1.3, 10.2), Vector3(3.2, 0.4, 11.9), 60],
		["aloe", Vector3(3.5, 0.9, 11.5), Vector3(3.14, 0.35, 12.5), 44], ["back", Vector3(3.8, 1.6, 12.9), Vector3(3.4, 1.6, 0.5), 72], ["up", Vector3(3.5, 1.4, 5.0), Vector3(3.5, 4.4, 9.5), 72]],
	"house": [["bed", Vector3(5.2, 1.6, 4.8), Vector3(1.2, 0.8, 1.2), 72], ["window", Vector3(0.6, 1.6, 4.6), Vector3(4.6, 1.2, 0.6), 72], ["landing", Vector3(6.2, 1.6, 4.7), Vector3(9.0, 1.0, 1.0), 72], ["bath", Vector3(10.2, 1.6, 4.8), Vector3(12.8, 1.0, 1.0), 72],
		["parlour", Vector3(5.6, -1.84, 5.6), Vector3(1.4, -2.54, 1.2), 72], ["parlour2", Vector3(0.5, -1.84, 0.8), Vector3(4.6, -2.54, 4.6), 72], ["hall", Vector3(8.2, -1.84, 5.6), Vector3(8.2, -2.24, 0.5), 72], ["kitchen", Vector3(10.7, -1.84, 5.5), Vector3(14.6, -2.54, 1.0), 72], ["stairs", Vector3(8.0, -1.84, 4.2), Vector3(9.3, -2.54, 1.0), 66],
		["up", Vector3(7.0, -1.74, 4.6), Vector3(8.6, -1.74, 0.4), 66], ["foot", Vector3(8.6, -1.84, 3.4), Vector3(9.5, -2.44, 0.6), 66], ["corner", Vector3(9.5, -1.0, 0.6), Vector3(6.4, 0.9, 0.7), 66], ["top", Vector3(5.6, 1.7, 0.75), Vector3(9.4, -1.6, 0.65), 66], ["over", Vector3(6.3, 1.7, 2.6), Vector3(9.0, -2.0, 0.6), 66]],
	"bar": [["door", Vector3(1.0, 1.65, 6.8), Vector3(8.0, 1.0, 1.5), 72], ["counter", Vector3(9.0, 1.6, 5.2), Vector3(4.0, 1.2, 0.6), 66]],
	"cigar_shop": [["shop", Vector3(1.0, 1.65, 5.6), Vector3(6.0, 1.0, 1.0), 72], ["store", Vector3(9.4, 1.6, 4.8), Vector3(12.0, 0.8, 1.2), 72]],
	"bakery": [["shop", Vector3(1.0, 1.65, 5.4), Vector3(5.5, 1.0, 0.8), 72]],
	"street": [["home", Vector3(1.0, 1.75, 1.2), Vector3(12.0, 2.4, -4.6), 66], ["bakery", Vector3(20.0, 1.7, 1.5), Vector3(28.0, 1.8, -5.0), 66], ["lane", Vector3(31.9, 1.7, -4.6), Vector3(31.9, 1.4, -14.0), 66], ["pub", Vector3(50.5, 1.7, 1.6), Vector3(58.0, 2.0, -5.0), 66], ["alley", Vector3(74.7, 1.7, -4.6), Vector3(74.7, 1.6, -18.0), 66], ["south", Vector3(24.0, 1.7, -2.0), Vector3(42.0, 2.6, 6.0), 66], ["square", Vector3(90.0, 1.9, 3.5), Vector3(106.0, 4.0, -8.0), 72], ["square2", Vector3(119.0, 1.9, 12.5), Vector3(98.0, 3.0, -4.0), 72], ["over", Vector3(-16.0, 34.0, 34.0), Vector3(48.0, 0.0, -4.0), 60],
		["mk_over", Vector3(-7, 34, 58), Vector3(-30, 0, 24), 62], ["mk_arch", Vector3(5.0, 1.75, 0.6), Vector3(-3.0, 2.6, 0.0), 66], ["mk_bend", Vector3(-4.0, 1.7, 0.2), Vector3(-12.0, 1.8, 0.6), 72], ["mk_out", Vector3(-10.0, 1.7, 4.0), Vector3(-12.0, 2.4, 16.0), 72],
		["mk_in", Vector3(-10.5, 1.75, 14.6), Vector3(-34.0, 4.6, 26.0), 72], ["mk_hall", Vector3(-13.6, 1.75, 26.4), Vector3(-30.0, 2.4, 26.6), 72], ["mk_tower", Vector3(-31.5, 1.8, 35.4), Vector3(-44.0, 9.0, 24.0), 72], ["mk_theatre", Vector3(-38.0, 1.8, 36.8), Vector3(-52.0, 4.0, 34.4), 66], ["mk_quay", Vector3(-44.0, 1.8, 39.6), Vector3(-14.0, 1.4, 45.0), 66], ["mk_north", Vector3(-22.0, 1.75, 20.4), Vector3(-36.0, 3.6, 12.0), 70], ["mk_cab", Vector3(-15.0, 1.75, 38.0), Vector3(-5.0, 3.0, 26.0), 70],
		["pk_over", Vector3(41, 34, 8), Vector3(41, 0, 25), 60], ["pk_gate", Vector3(39.3, 1.72, 2.6), Vector3(41.6, 1.3, 6.0), 60], ["pk_rail", Vector3(35.9, 1.45, 4.0), Vector3(34.6, 0.75, 5.9), 44], ["pk_in", Vector3(34.4, 1.75, 6.9), Vector3(38.5, 1.2, 14.0), 72],
		["pk_bench", Vector3(35.6, 1.55, 12.2), Vector3(36.6, 0.5, 14.3), 50], ["pk_house", Vector3(40.0, 1.75, 13.8), Vector3(41.4, 1.8, 22.0), 62], ["pk_door", Vector3(40.4, 1.7, 18.6), Vector3(41.4, 1.3, 22.0), 60], ["pk_back", Vector3(41.3, 1.7, 20.4), Vector3(38.5, 1.6, 6.0), 72]],
	"hill": [["over", Vector3(14, 46, 6), Vector3(-2, 0, -56), 66], ["square", Vector3(-24.0, 1.75, -26.5), Vector3(-4.0, 8.0, -70.0), 74], ["front", Vector3(-5.0, 1.7, -50.0), Vector3(-5.0, 12.0, -74.0), 82], ["east", Vector3(-20.0, 1.75, -58.0), Vector3(34.0, 4.0, -58.0), 68],
		["archive", Vector3(-22.0, 1.75, -42.0), Vector3(-44.0, 4.0, -56.0), 70], ["lane", Vector3(38.0, 1.75, -42.0), Vector3(90.0, 2.0, -46.0), 68], ["gate", Vector3(69.0, 1.75, -44.0), Vector3(69.0, 2.0, -90.0), 66], ["graves", Vector3(58.0, 1.75, -60.0), Vector3(90.0, 1.4, -94.0), 68],
		["crypt", Vector3(86.0, 1.7, -87.0), Vector3(90.0, 1.6, -94.0), 62], ["cloister", Vector3(-57.0, 1.75, -42.0), Vector3(-84.0, 1.9, -52.0), 72], ["garth", Vector3(-82.0, 1.7, -38.0), Vector3(-60.0, 2.4, -58.0), 72], ["down", Vector3(-24.0, 1.75, -30.0), Vector3(-24.0, 2.6, -18.0), 66]],
	"crypt": [["in", Vector3(2.4, 1.65, 6.0), Vector3(2.4, 0.9, 1.5), 74], ["coffin", Vector3(1.0, 1.7, 3.3), Vector3(2.5, 0.5, 1.5), 66]],
	"shut_house": [["in", Vector3(1.4, 1.65, 5.2), Vector3(4.6, 1.0, 1.4), 78], ["bed", Vector3(5.6, 1.7, 1.9), Vector3(1.2, 1.1, 3.3), 74]],
	"sleeper": [["in", Vector3(8.5, 1.65, 2.2), Vector3(3.5, 1.1, 1.0), 74], ["berth", Vector3(2.5, 1.65, 2.2), Vector3(6.0, 0.9, 0.8), 74]],
	"loft": [["in", Vector3(6.7, 1.65, 5.6), Vector3(3.5, 1.0, 1.5), 76], ["bed", Vector3(4.2, 1.7, 3.4), Vector3(6.8, 0.6, 1.0), 72]],
	"sewer": [["lane", Vector3(39.0, 1.75, -10.0), Vector3(40.0, 1.5, 12.0), 72], ["cistern", Vector3(40.0, 1.8, 19.0), Vector3(41.0, 1.6, 34.0), 78], ["west", Vector3(-31.2, 1.75, 22.0), Vector3(-30.0, 1.5, 44.0), 72], ["outfall", Vector3(-38.0, 1.75, 31.2), Vector3(-48.0, 1.5, 30.0), 66],
		["camp", Vector3(-24.0, 1.75, 103.0), Vector3(-14.0, 1.2, 107.0), 78], ["den", Vector3(-5.0, 1.75, -53.6), Vector3(-7.2, 0.8, -57.6), 76], ["bones", Vector3(62.0, 1.75, -87.0), Vector3(80.0, 1.2, -89.0), 70], ["beggars", Vector3(70.4, 1.75, 24.4), Vector3(77.0, 1.0, 21.0), 74],
		["store", Vector3(128.6, 1.75, 72.0), Vector3(135.0, 1.0, 78.0), 74], ["meet", Vector3(-30.9, 1.75, 92.0), Vector3(-26.0, 1.6, 84.0), 76], ["ladder", Vector3(103.2, 1.75, -11.0), Vector3(104.0, 1.9, -16.0), 66], ["ratman", Vector3(5.6, 1.75, 93.6), Vector3(3.0, 1.0, 97.4), 76]],
	"rail": [["over", Vector3(-30, 52, 176), Vector3(-66, 0, 104), 70], ["yard", Vector3(-62.0, 1.75, 76.5), Vector3(-50.0, 6.0, 104.0), 74], ["hotel", Vector3(-60.0, 1.75, 98.0), Vector3(-44.0, 5.0, 74.0), 70], ["hall", Vector3(-52.0, 1.75, 101.0), Vector3(-52.0, 1.9, 124.0), 72],
		["shed", Vector3(-74.0, 1.75, 114.6), Vector3(-30.0, 3.4, 119.0), 72], ["train", Vector3(-24.0, 1.75, 126.0), Vector3(-42.0, 1.8, 119.0), 66], ["sleeper", Vector3(-78.0, 1.7, 128.6), Vector3(-71.0, 1.8, 134.0), 66], ["cinder", Vector3(-22.0, 1.75, 143.0), Vector3(-80.0, 3.4, 145.0), 68],
		["works", Vector3(-91.0, 1.75, 86.0), Vector3(-112.0, 4.6, 108.0), 76], ["retorts", Vector3(-94.0, 1.75, 126.0), Vector3(-106.0, 2.6, 137.0), 72], ["fires", Vector3(-102.0, 1.7, 130.0), Vector3(-110.0, 1.6, 138.0), 66], ["goods", Vector3(-80.0, 1.75, 92.0), Vector3(-79.0, 2.4, 124.0), 68]],
	"harbor": [["quay", Vector3(1.0, 1.7, 0.8), Vector3(14.0, 1.8, 0.0), 66], ["ships", Vector3(20.0, 1.7, -2.0), Vector3(30.0, 2.6, 10.0), 66], ["customs", Vector3(32.0, 1.7, 2.6), Vector3(44.0, 3.0, -6.0), 66], ["shop", Vector3(83.0, 1.7, 1.0), Vector3(90.0, 1.8, -6.0), 66], ["over", Vector3(-10.0, 26.0, 30.0), Vector3(40.0, 0.0, -2.0), 60]],
	"night_road": [["houses", Vector3(-3.0, 1.7, 1.0), Vector3(14.0, 2.4, -1.5), 66], ["gate", Vector3(28.0, 1.7, 0.8), Vector3(41.0, 4.4, 0.0), 66], ["forest", Vector3(54.0, 1.8, 0.0), Vector3(66.0, 1.6, 1.0), 66], ["bridge", Vector3(82.0, 1.9, 2.0), Vector3(92.0, 0.6, 3.0), 66], ["branch", Vector3(113.0, 1.8, 1.0), Vector3(121.0, 1.6, -1.0), 66], ["house", Vector3(143.0, 1.8, 0.5), Vector3(150.0, 1.8, -6.0), 66], ["over", Vector3(30.0, 30.0, 34.0), Vector3(90.0, 0.0, 0.0), 60], ["vine", Vector3(148.5, 1.8, 0.0), Vector3(150.0, 1.4, -6.0), 60],
		["walk", Vector3(9.0, 1.7, 0.9), Vector3(24.0, 2.6, -1.2), 66], ["back", Vector3(12.0, 1.7, 0.4), Vector3(-5.0, 2.8, 0.2), 66], ["north", Vector3(5.6, 1.7, 2.6), Vector3(5.2, 3.0, -5.6), 72], ["south", Vector3(29.6, 1.7, -2.6), Vector3(30.6, 3.0, 5.6), 72], ["row", Vector3(18.0, 15.0, 15.0), Vector3(20.0, 2.0, -3.0), 66]],
}

## Her in the bed and on its edge, as the prologue shows it: from the side and through the game's own camera.
func _bed() -> void:
	for id in ["house", "cigar_shop"]:
		var a := Area.new()
		Rooms.new().plan(a, id)
		a.finish(mats, ThemeDB.fallback_font)
		stage.add_child(a)
		look.set_area(a.look)
		look.set_lamps(a.lamps, 0)
		look.set_time(1.0, 0.0, 0.0, Vector3(-0.55, 0.60, 0.58).normalized(), Vector3(0, 1, 0))
		var w := "bed" if id == "house" else "cot"
		var her := Person.new()
		stage.add_child(her)
		her.set_up("you", level, mats)
		for pose in ["lie", "sit"]:
			var q: Array = a.spots[w + "_" + pose]
			her.position = q[0]
			her.rotation.y = q[1]
			her.idle_clip = "LayToIdle" if pose == "lie" else "Sitting_Idle_Loop"
			her.play(her.idle_clip, 0.0)
			her.ap.seek(0.0, true)
			her.ap.speed_scale = 0.0
			await shoot(w + "_" + pose, q[0] + Vector3(1.4, 1.3, 2.4), q[0] + Vector3(0, 0.4, 0), 50.0, 6)
			var c: Array = a.spots.get(w + "_cam_" + pose, [])
			if not c.is_empty():
				her.visible = pose != "lie"
				await shoot(w + "_cam_" + pose, c[0], c[1], c[2], 4)
				her.visible = true
		a.queue_free()
		her.queue_free()

func _area(spec: String) -> void:
	var id := spec.get_slice(":", 0)
	var only := spec.get_slice(":", 1).split(",", false) if ":" in spec else PackedStringArray()
	var t := Time.get_ticks_msec()
	var a := Area.new()
	var plan: Object = Plans.planner(id)
	plan.plan(a, id)
	a.planner = plan
	var t1 := Time.get_ticks_msec()
	a.finish(mats, load("res://games/turned2/art/cinzel.ttf"))          # (the game's SIGN_FONT)
	stage.add_child(a)
	print("AREA ", id, ": planned ", t1 - t, " ms, made ", Time.get_ticks_msec() - t1, " ms, ", a.tris, " triangles, ", a.lamps.size(), " lamps")
	look.set_area(a.look)
	look.set_light(Mats.Air.read(id, level))
	look.set_lamps(a.lamps, [0, 1, 4, 8][level])
	var night := Vector3(-0.4, 0.55, 0.6).normalized()
	for time in ([spec.get_slice(":", 2)] if spec.count(":") > 1 else ["day", "night"] if id in Plans.CITY else (["night"] if id in ["harbor", "night_road", "priest_house", "greenhouse", "sewer"] else ["day"])):
		if time == "day":
			look.set_time(1.0, 0.0, 0.0, Vector3(-0.55, 0.60, 0.58).normalized(), night)
		else:
			look.set_time(0.0, 0.0, 1.0, Vector3(0.4, -0.5, 0.3).normalized(), night)
		var i := 0
		for q in SHOTS[id]:
			if only.is_empty() or str(i) in only:
				a.seen_from(q[1])
				await shoot(id + "_" + time + "_" + str(q[0]), q[1], q[2], q[3], 6)
				print("   draws ", RenderingServer.viewport_get_render_info(view.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.viewport_get_render_info(view.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
			i += 1

func shoot(name: String, from: Vector3, to: Vector3, fov: float = 58.0, frames: int = 14) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	look.eye = from + (to - from).limit_length(0.9) + Vector3(0, 0.9, 0)
	for i in frames:
		look.tick(1.0 / 30.0)
		await process_frame
	view.get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.9)
	print("SHOT ", name)

func _street() -> void:
	var t := Time.get_ticks_msec()
	var b := Build.new()
	var k := Kit.new(b)
	b.wet = 1.0
	b.use("cobble")
	for i in 5:
		b.quad(Vector3(-12 + i * 8, 0, 4), Vector3(-4 + i * 8, 0, 4), Vector3(-4 + i * 8, 0, -3.5), Vector3(-12 + i * 8, 0, -3.5))
	b.use("flagstone")
	b.box(Vector3(8, 0.07, -4.6), Vector3(40, 0.14, 2.2), 0.02)
	k.at(-8, 0.14, -5.7)
	k.house({"w": 9.0, "floors": 3, "door": 1, "hood": "pediment", "door_paint": Color("2b1a14")})
	k.at(1, 0.14, -5.7)
	k.house({"w": 8.0, "floors": 3, "layer": "brick_brown", "hood": "hood", "roof": "parapet", "shop": {"name": "BAKERY", "paint": Color("1f4034"), "awning": [Color("7a1f22"), Color("d8ccb0")], "door": 4.0, "goods": "bread"}})
	k.at(9, 0.14, -5.7)
	k.house({"w": 7.0, "floors": 2, "layer": "ashlar", "hood": "brick", "roof": "gable", "door": 0, "rise": 0.0, "shut": Color("24423a")})
	b.xf = Transform3D.IDENTITY
	k.gas_lamp(Vector3(-2.4, 0.14, -3.9))
	k.gas_lamp(Vector3(9.6, 0.14, -3.9))
	k.tree(Vector3(17.5, 0, -2), 7.0, 0.8)
	k.bench(Vector3(5.0, 0.14, -4.9), 0.0)
	k.planter(Vector3(6.6, 0.14, -4.9))
	k.railings(Vector3(-7, 0.14, -3.8), Vector3(-3.4, 0.14, -3.8))
	b.prop("Barrel", Vector3(8.6, 0.14, -5.0))
	b.prop("Crate_Wooden", Vector3(9.4, 0.14, -4.9), 0.3)
	for i in 14:
		k.fallen(Vector3(randf_range(-6, 16), 0.01, randf_range(-3, 3)), 0.7)
	print("built ", Time.get_ticks_msec() - t, " ms, ", b.tris, " triangles")
	b.finish(stage, mats.by_kind)
	print("made ", Time.get_ticks_msec() - t, " ms")
	look.set_area({"rain": 0.8, "wet": 1.0, "leaves": 1.0})
	look.set_lamps(k.lamps, 2)
	var you := Person.new()
	stage.add_child(you)
	you.set_up("you_coat", level, mats)
	you.position = Vector3(1.0, 0, 0)
	you.rotation.y = 2.4
	you.walk_at(1.6)
	var night := Vector3(-0.4, 0.55, 0.6).normalized()
	look.set_time(0.0, 0.0, 1.0, Vector3(0.4, -0.5, 0.3).normalized(), night)
	await shoot("street_night", Vector3(-5.0, 1.9, 5.4), Vector3(4.0, 1.9, -4.0))
	await shoot("street_near", Vector3(2.4, 1.6, 2.2), Vector3(0.6, 1.25, -3.0), 50)
	look.set_area({"rain": 0.0, "wet": 0.35, "leaves": 1.0})
	look.set_time(1.0, 0.0, 0.0, Vector3(-0.55, 0.55, 0.62).normalized(), night)
	await shoot("street_day", Vector3(-5.0, 2.2, 7.4), Vector3(4.0, 2.6, -4.0), 66)
	look.set_time(0.4, 1.0, 0.0, Vector3(0.93, 0.16, 0.30).normalized(), night)
	await shoot("street_dusk", Vector3(-9.0, 1.7, 1.4), Vector3(10.0, 2.2, -2.0), 62)

## Her hands on her face and her neck, sitting on the bed: [name, hand, where (rest body: bone + point), palm, fingers].
func _hands() -> void:
	look.set_area({"indoor": true, "ambient": Color("b8b4a8"), "amb": 0.9})
	look.set_lamps([], 0)
	look.set_time(1.0, 0.0, 0.0, Vector3(-0.35, 0.60, 0.78).normalized(), Vector3(0, 1, 0))
	var her := Person.new()
	stage.add_child(her)
	her.set_up("you", level, mats)
	her.idle_clip = "Sitting_Idle_Loop"
	her.play("Sitting_Idle_Loop", 0.0)
	for i in 4:
		await process_frame
	for q in Person.FACE_AND_NECK:
		her.touch_self(q, 0.05)
		for i in 40:
			await process_frame
		var h := her.head()
		await shoot("hand_" + q + "_front", h + Vector3(0.12, 0.02, 1.05), h + Vector3(0, -0.10, 0), 44.0, 3)
		await shoot("hand_" + q + "_side", h + Vector3(0.95, 0.05, 0.42), h + Vector3(0, -0.10, 0), 44.0, 3)
		await shoot("hand_" + q + "_right", h + Vector3(-0.85, 0.05, 0.60), h + Vector3(0, -0.10, 0), 44.0, 3)

func _people() -> void:
	var b := Build.new()
	b.use("flagstone")
	b.quad(Vector3(-20, 0, 6), Vector3(20, 0, 6), Vector3(20, 0, -6), Vector3(-20, 0, -6))
	b.finish(stage, mats.by_kind)
	look.set_area({"cover": 0.5})
	look.set_time(1.0, 0.0, 0.0, Vector3(-0.45, 0.55, 0.7).normalized(), Vector3.UP)
	look.set_lamps([], 0)
	var ids := ["you", "you_coat", "watcher", "vendor", "newspaper", "coachman", "lamplighter", "tavernkeep", "witness", "shopkeeper", "owner", "patron1", "patron2", "gent", "docker", "parasol", "maid", "widow", "oldman", "hunter", "boy", "grinder", "flowers", "baker", "washer"]
	var ps := {}
	for i in ids.size():
		var p := Person.new()
		stage.add_child(p)
		p.set_up(ids[i], level, mats)
		p.position = Vector3((i % 9 - 4) * 0.95, 0, -2.6 * (i / 9))
		ps[ids[i]] = p
	ps["you"].wear("scarf", Color(0.36, 0.05, 0.07), mats)
	ps["you"].skin.set_shader_parameter("marks", 1.0)
	await shoot("people", Vector3(0, 1.7, 5.4), Vector3(0, 1.0, -0.4), 60)
	ps["watcher"].idle_clip = "Idle_FoldArms_Loop"
	ps["vendor"].idle_clip = "Idle_Talking_Loop"
	ps["lamplighter"].idle_clip = "Idle_Lantern_Loop"
	for q in ["watcher", "vendor", "lamplighter"]:
		ps[q].walk_at(0.0)
	await shoot("people_men", Vector3(-0.4, 1.45, 3.3), Vector3(-0.4, 0.95, 0), 62, 30)
	await shoot("people_side", Vector3(5.4, 1.45, 0.9), Vector3(-0.4, 0.95, -0.2), 50, 4)
	await shoot("you_face", Vector3(-3.5, 1.62, 0.85), Vector3(-3.8, 1.50, 0), 34)
	ps["you"].take_off("scarf")
	ps["you"].reach("hand_l", Vector3(0.10, 1.42, 0.10))
	await shoot("you_neck", Vector3(-3.1, 1.60, 0.70), Vector3(-3.8, 1.46, 0), 34, 24)
	for q in ps:
		ps[q].rotation.y = PI
	await shoot("people_back", Vector3(0, 1.7, 5.4), Vector3(0, 1.0, -0.4), 60)
	for q in ps:
		ps[q].rotation.y = PI * 0.4
		ps[q].walk_at(1.6)
	await shoot("people_walk", Vector3(-2.0, 1.5, 3.2), Vector3(-2.2, 1.0, -0.4), 50)

func _props() -> void:
	var b := Build.new()
	Build._load_props()
	b.use("flagstone")
	b.quad(Vector3(-20, 0, 12), Vector3(20, 0, 12), Vector3(20, 0, -12), Vector3(-20, 0, -12))
	var names: Array = Build._props.keys()
	names.sort()
	var x := -8.0
	var z := 3.0
	for n in names:
		var bb := Build.prop_box(n)
		if x + bb.size.x > 8.0:
			x = -8.0
			z -= 1.7
		b.prop(n, Vector3(x - bb.position.x, 0, z))
		x += bb.size.x + 0.25
	b.finish(stage, mats.by_kind)
	look.set_area({"cover": 0.4})
	look.set_time(1.0, 0.0, 0.0, Vector3(-0.45, 0.75, 0.5).normalized(), Vector3.UP)
	look.set_lamps([], 0)
	await shoot("props", Vector3(0, 7.5, 8.5), Vector3(0, 0, -1.5), 60)

## Every zoom card, in English and in Spanish: do the words fit and are they in the game's own letters?
func _cards() -> void:
	var h: Object = load("res://scripts/games/turned2/turned2_hud.gd").new()
	root.add_child(h)
	load("res://scripts/games/turned2/turned2_i18n.gd").install(h)
	var v: Control = load("res://scripts/games/turned2/turned2_card_view.gd").new()
	root.add_child(v)
	v.title_font = h.title_font()
	v.book_font = h.body_font()
	h.visible = false
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for id in ["coat_pocket", "matches", "note", "watch", "watch_broken", "list", "list_crossed"]:
			v.open(id)
			for i in 45:
				await process_frame
			root.get_texture().get_image().save_jpg(out + "/card_%s_%s.jpg" % [id, lang], 0.9)
			v.close()
	TranslationServer.set_locale("en")

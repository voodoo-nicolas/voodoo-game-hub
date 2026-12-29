extends SceneTree

## Red Mist: pictures of the 3D valley alone (no menus, no sights).
##   python tools/solo_run.py "" res://tools/red_mist_shots.gd <folder> <contracts, e.g. 5,11> [skin] [quality] [spots ...] --size 1280x720 --timeout 60 --renderer forward_plus
## A spot: "all" (the whole valley), "t0" .. (that target at 9x, the rules' hit boxes drawn over it), "x:y:zoom", "chase" (behind
## a bullet to the first target), "fight" (like t0, everybody shooting). Default: all t0.

const E = preload("res://scripts/games/red_mist/red_mist_engine.gd")
const Scenery = preload("res://scripts/games/red_mist/red_mist_scenery.gd")
const World = preload("res://scripts/games/red_mist/red_mist_world.gd")

var e
var world
var boxes := Control.new()
var mid := Vector2(1200, 600)
var sc := 0.53
var out := ""
var list: Array = []
var spots: Array = []
var at := 0
var n := 0
var no := 0
var skin := "classic"
var q := 2
var hits := false
var t0 := 0
var tick0 := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	list = Array((a[1] if a.size() > 1 else "0").split(","))
	skin = a[2] if a.size() > 2 else "classic"
	q = int(a[3]) if a.size() > 3 else 2
	spots = a.slice(4) if a.size() > 4 else ["all", "t0"]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	world = World.new()
	root.add_child(world)
	boxes.draw.connect(_boxes)
	root.add_child(boxes)
	_next()

func _next() -> void:
	no = int(list.pop_front())
	e = E.new()
	e.reset("contract", 1, no)
	t0 = Time.get_ticks_msec()
	world.build(e, Scenery.palette(e.loc, skin, e.tod, e.wx), skin, q)
	print("SHOT built %s in %d ms" % [e.loc, Time.get_ticks_msec() - t0])
	at = 0
	n = 0

func _px() -> Vector2:
	return root.get_visible_rect().size

func _boxes() -> void:
	if not hits:
		return
	var px := _px()
	for tg in e.targets:
		var u: float = E.upm(tg.d)
		var foot: Vector2 = e.target_pos(tg)
		var body := Rect2(foot.x - E.BODY_W * 0.5 * u, foot.y - (E.BODY_H - E.HEAD_R * 2.0) * u, E.BODY_W * u, (E.BODY_H - E.HEAD_R * 2.0) * u)
		body.position = (body.position - mid) * sc + px * 0.5
		body.size *= sc
		boxes.draw_rect(body, Color(1, 1, 0, 0.8), false, 1.0)
		boxes.draw_arc((foot - Vector2(0, (E.BODY_H - E.HEAD_R) * u) - mid) * sc + px * 0.5, E.HEAD_R * u * sc, 0, TAU, 24, Color(0, 1, 1, 0.9), 1.0)

func _process(dt: float) -> bool:
	n += 1
	e.step(minf(dt, 0.05))
	var s: String = spots[at]
	var one: float = _px().x / 2400.0
	hits = false
	var wait := 7
	if s == "all":
		mid = Vector2(1200, 620)
		sc = one
	elif s.begins_with("t") or s == "fight":
		var tg: Dictionary = e.targets[mini(int(s.substr(1)), e.targets.size() - 1)]
		mid = e.target_pos(tg) - Vector2(0, 0.9 * E.upm(tg.d))
		sc = one * 9.0
		hits = s != "fight"
		if s == "fight":
			wait = 24
			if not e.combat:
				e._start_combat()
	elif s.contains(":"):
		var f := s.split(":")
		mid = Vector2(float(f[0]), float(f[1]))
		sc = one * float(f[2])
	world.tick(dt, 0.0)
	world.sync(dt)
	if s == "chase":
		var tg: Dictionary = e.targets[0]
		wait = 6
		world.chase(0.88, world._stand(tg, e.target_pos(tg)) + Vector3(0, 1.4, 0), 0.0)
	else:
		world.aim(mid, sc, _px())
	boxes.queue_redraw()
	if s == "perf":                            # a slow sweep at 1x and at 8x, milliseconds a frame
		sc = one * (1.0 if n < 50 else 8.0)
		mid = Vector2(900.0 + n * 6.0, 650.0)
		if n == 20 or n == 60:
			tick0 = Time.get_ticks_usec()
		if n == 48 or n == 88:
			print("SHOT perf %s q%d %s: %.1f ms" % [e.loc, q, "1x" if n == 48 else "8x", (Time.get_ticks_usec() - tick0) / 28000.0])
		wait = 90
	if n >= wait:
		n = 0
		var im := root.get_texture().get_image()
		im.save_jpg("%s/%02d_%s_%s_%s.jpg" % [out, no, e.loc, skin, s.replace(":", "_")], 0.9)
		print("SHOT %s at %d ms, %d fps" % [s, Time.get_ticks_msec() - t0, Engine.get_frames_per_second()])
		at += 1
		if at >= spots.size():
			if list.is_empty():
				return true
			_next()
	return false

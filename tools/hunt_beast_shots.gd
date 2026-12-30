extends SceneTree

## The Hunt: pictures of the animals as the game draws them.
##   python tools/solo_run.py "" res://tools/hunt_beast_shots.gd <folder> <ids, comma> <poses, comma> --size 1280x720 --timeout 60 --renderer forward_plus
## poses: stand walk run graze alert fall xray. One picture an id, a cell a pose (4 across), or `zoo`: one pose, all ids in one picture.

const Beast = preload("res://scripts/games/sniper_hold/sniper_hold_beast.gd")
var out := ""
var ids: Array = []
var poses: Array = []
var zoo := false
var n := 0
var nodes: Array = []
var cam := Camera3D.new()

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	ids = Array(a[1].split(","))
	poses = Array(a[2].split(","))
	zoo = a.size() > 3 and a[3] == "zoo"
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("5d6f68") if poses != ["xray"] else Color("0c141c")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8c8d8")
	e.ambient_light_energy = 0.55
	we.environment = e
	root.add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.9, 0.5, 0)
	l.light_energy = 1.3
	l.shadow_enabled = true
	root.add_child(l)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0, 0, 30)
	root.add_child(cam)
	_next()

func _next() -> void:
	for x in nodes:
		x.queue_free()
	nodes.clear()
	n = 0
	var cells: Array = []
	if zoo:
		for i in ids:
			cells.append([i, poses[0]])
	else:
		for p in poses:
			cells.append([ids[0], p])
	var cols := ceili(sqrt(cells.size() * 1.5)) if cells.size() > 1 else 1
	var rows := ceili(cells.size() / float(cols))
	cam.size = rows * 10.0
	if cols * 10.0 * 0.5625 > cam.size:
		cam.size = cols * 10.0 * 0.5625
	for k in cells.size():
		var b := Beast.new()
		b.setup(cells[k][0])
		root.add_child(b)
		nodes.append(b)
		_pose(b, cells[k][1])
		var sc := 8.2 / maxf(b.rig.long, (b.rig.info.hi[1]) * 1.05)
		var t := b.rig.place(Vector3.ZERO, 0.45 if cells[k][1] != "xray" else 0.0, 0.0)
		b.transform = Transform3D(Basis.from_scale(Vector3.ONE * sc), Vector3((k % cols - (cols - 1) * 0.5) * 10.0 - sc * (b.rig.info.hi[0] + b.rig.info.lo[0]) * 0.5, ((rows - 1) * 0.5 - k / cols) * 10.0 - 4.2, 0)) * t

func _pose(b, p: String) -> void:
	var r = b.rig
	match p.rstrip("0123456789"):
		"walk":
			r.speed = 1.2
		"run":
			r.speed = 12.0
		"graze":
			r.want_graze = 1.0
		"alert":
			r.want_alert = 1.0
			r.want_look = 0.8
		"fall":
			r.fall = 1.0
	var steps := 60 + int(p.lstrip("abcdefghijklmnopqrstuvwxyz")) * 3
	for i in steps:
		r.step(0.033)
	b.sync()
	if p == "xray":
		b.set_xray(1.0)

func _process(_dt: float) -> bool:
	n += 1
	if n == 6:
		var name: String = ("zoo_" + poses[0]) if zoo else ids[0]
		root.get_texture().get_image().save_png(out + "/" + name + ".png")
		print("SHOT ", name)
		if zoo:
			return true
		ids.pop_front()
		if ids.is_empty():
			return true
		_next()
	return false

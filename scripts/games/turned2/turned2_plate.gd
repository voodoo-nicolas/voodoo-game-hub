extends RefCounted

## Turned (3D): under the photographer's cloth (docs/turned2/CITY_SCRIPT.md, errand 7). On the ground glass the city hangs upside
## down; mouse, finger, stick or arrows move it. When the thing he asked for stands on the cross, A opens the shutter for eight
## seconds, and whoever moves in them begins again. The plate is a real picture of what stood there: it is kept, small and grey,
## in user://turned2_plates and shown brown in the notebook and on her wall.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Finds = preload("res://scripts/games/turned2/turned2_finds.gd")

const DIR := "user://turned2_plates/"
const SECONDS := 8.0
const NEAR := 0.075                    # how far from the cross it may stand, radians
const SHAKE := 0.022                   # how much she may move in all
const SEPIA := Color(1.0, 0.86, 0.66)

var world
var on := false
var id := ""
var v := Vector2.ZERO                  # yaw and pitch of the view
var left := -1.0                       # the shutter is open for so long yet (-1 = shut)
var ready_ := false                    # it stands on the cross
var _want := Vector2.ZERO
var _eye := Vector3.ZERO
var _push := Vector2.ZERO
var _shaken := 0.0
var _t := 0.0
var _off := 0.0
var _said := false
var _view: Control = null
var _done := -1.0                      # the shutter has fallen: a moment of dark

func _init(p_world) -> void:
	world = p_world

func begin(p_id: String) -> void:
	id = p_id
	var q: Dictionary = Finds.PLATES[id]
	var at: Vector3 = Finds.WHERE[q.at][1]
	at.y = world.area.ground(at)
	_eye = at + Vector3(0, float(q.get("up", 1.42)), 0)
	var to: Vector3 = ((q.aim as Vector3) - _eye) * Vector3(1, 0, 1)
	_eye += to.normalized() * float(q.get("ahead", 0.0))         # (over the railing, not through it)
	_want = _angles(q.aim)
	v = _want + Vector2(0.30 if id != "church" else -0.34, -0.16)
	on = true
	left = -1.0
	ready_ = false
	_push = Vector2.ZERO
	_t = 0.0
	_off = 0.0
	_said = false
	_done = -1.0
	world.mode = "plate"
	world.halt()
	world.player.put(at, _want.x)
	world.hud.prompt_at = Vector3.INF
	world.hud.a_label = ""
	world.rig._cut(_eye, q.aim, q.fov, 0.0)
	world.rig._shot["fixed"] = true
	world.rig._shot["hide"] = true
	world.rig._shot["aim"] = _aim
	world._lens("flip", 1.0)
	_view = Glass.new()
	_view.plate = self
	world.hud.add_child(_view)
	world.hud.move_child(_view, 0)
	TSfx.play(world, "cloth", -5.0)
	if not world.engine.has_flag("under_cloth"):
		world.engine.set_flag("under_cloth")
		world.hud.say(Text.DIALOGUE["sQ7_6"], "inner", "", 5.5)

func stop() -> void:
	if not on:
		return
	on = false
	world._lens("flip", 0.0)
	if _view != null and is_instance_valid(_view):
		_view.queue_free()
	_view = null
	world.hud.a_label = ""
	if world.mode == "plate":
		world.mode = "play"
		world.rig.free_look()

## Turned by the player: yaw and pitch, radians. (What hangs upside down goes the other way: like this it follows the hand.)
func turn(d: Vector2) -> void:
	_push -= d

func _angles(p: Vector3) -> Vector2:
	var d := (p - _eye).normalized()
	return Vector2(atan2(d.x, d.z), asin(clampf(d.y, -1.0, 1.0)))

func _aim() -> void:
	world.rig._shot.from = _eye
	world.rig._shot.to = _eye + Vector3(sin(v.x) * cos(v.y), sin(v.y), cos(v.x) * cos(v.y)) * 3.0

func away() -> Vector2:
	return Vector2(wrapf(v.x - _want.x, -PI, PI), v.y - _want.y)

func tick(dt: float) -> void:
	if not on:
		return
	_t += dt
	var j: Vector2 = world.hud.look_stick()
	var up := -1.0 if world.rig.invert_y else 1.0
	if j.length() > 0.12:
		_push += Vector2(j.x, j.y * up) * 0.9 * dt * world.rig.speed
	var d: Vector2 = world._input_dir()
	if d.length() > 0.12:
		_push += Vector2(d.x, d.y) * 0.75 * dt
	if _done >= 0.0:
		_done += dt
		if _done > 0.7:
			_finish()
		return
	if left >= 0.0:
		_shaken += _push.length()
		_push = Vector2.ZERO
		if _shaken > SHAKE:                                  # two of everything
			left = -1.0
			TSfx.play(world, "shutter", -8.0, 0.8)
			world.hud.say(Text.DIALOGUE["sQ7_10"], "inner", "", 4.2)
			return
		var was := ceilf(left)
		left -= dt
		if ceilf(left) != was and left > 0.0:
			TSfx.play(world, "tick", -12.0)
		if not _said and left < SECONDS - 0.9 and not _first_done():
			_said = true
			var e = world.engine
			world.hud.say(Text.DIALOGUE["sQ7_8" if e.path == "fight" else ("sQ7_9" if e.path == "embrace" else "sQ7_7")], "inner", "", 5.0)
		if left <= 0.0:
			_expose()
		world.hud.a_label = ""
		return
	v += _push
	_push = Vector2.ZERO
	var o := away()
	v = _want + Vector2(clampf(o.x, -1.1, 1.1), clampf(o.y, -0.5, 0.6))
	ready_ = away().length() < NEAR * (1.25 if ready_ else 1.0)
	_off = 0.0 if ready_ else _off + dt
	world.hud.a_label = "expose" if ready_ else ("away" if _off > 0.6 and _t > 1.5 else "")
	world.hud.a_active = world.hud.a_label != ""

func press() -> void:
	if not on or left >= 0.0 or _done >= 0.0:
		return
	if ready_:
		left = SECONDS
		_shaken = 0.0
		world.hud.clear_caption()
		TSfx.play(world, "shutter", -2.0)
	elif world.hud.a_label == "away":
		stop()

func _first_done() -> bool:
	for k in Finds.PLATES:
		if world.engine.has_flag("plate_" + str(k)):
			return true
	return false

func _expose() -> void:
	left = -1.0
	_done = 0.0
	TSfx.play(world, "shutter", -2.0, 0.92)
	keep(world, id, 0.62)

func _finish() -> void:
	var what := id
	stop()
	world.act2.city.errands.plate_taken(what)

## Keeps what the camera sees now: the middle of it, small and grey. part: how much of the height.
static func keep(w, name_: String, part: float, aspect: float = 1.333) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var im: Image = w.get_viewport().get_texture().get_image()
	if im == null or im.is_empty():
		return
	var h := int(im.get_height() * part)
	var wide := mini(int(h * aspect), im.get_width())
	im = im.get_region(Rect2i((im.get_width() - wide) / 2, (im.get_height() - h) / 2, wide, h))
	im.convert(Image.FORMAT_RGB8)
	im.resize(int(300 * aspect), 300, Image.INTERPOLATE_LANCZOS)
	im.adjust_bcs(1.12, 1.18, 0.0)
	DirAccess.make_dir_recursive_absolute(DIR)
	im.save_jpg(DIR + name_ + ".jpg", 0.88)
	_kept.erase(name_)

static var _kept := {}

## The picture of a plate, or an empty brown one (another phone has it, or there was no screen).
static func picture(name_: String) -> Texture2D:
	if not _kept.has(name_):
		var im: Image = null
		if FileAccess.file_exists(DIR + name_ + ".jpg"):
			im = Image.load_from_file(DIR + name_ + ".jpg")
		if im == null or im.is_empty():
			im = Image.create(32, 24, false, Image.FORMAT_RGB8)
			im.fill(Color(0.52, 0.52, 0.52))
		im.generate_mipmaps()
		_kept[name_] = ImageTexture.create_from_image(im)
	return _kept[name_]

## A new story: the plates of the old one go.
static func forget() -> void:
	_kept.clear()
	for k in ["tower", "barge", "church", "portrait"]:
		if FileAccess.file_exists(DIR + k + ".jpg"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + k + ".jpg"))

## The black cloth round the ground glass, the cross on it, and the eight seconds.
class Glass extends Control:
	var plate
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_dt: float) -> void:
		queue_redraw()
	func glass() -> Rect2:
		var h := minf(size.y * 0.74, size.x * 0.92 / 1.333)
		return Rect2((size - Vector2(h * 1.333, h)) * 0.5, Vector2(h * 1.333, h))
	func _draw() -> void:
		var r := glass()
		var k: float = plate.world.hud._k()
		var cloth := Color(0.012, 0.010, 0.012)
		draw_rect(Rect2(0, 0, size.x, r.position.y), cloth)
		draw_rect(Rect2(0, r.end.y, size.x, size.y - r.end.y), cloth)
		draw_rect(Rect2(0, r.position.y, r.position.x, r.size.y), cloth)
		draw_rect(Rect2(r.end.x, r.position.y, size.x - r.end.x, r.size.y), cloth)
		var soft := r.size.y * 0.16                              # the glass grows dark towards its rim
		var none := Color(cloth, 0.0)
		for q in [[r.position, Vector2(r.end.x, r.position.y), Vector2(0, soft)], [Vector2(r.position.x, r.end.y), r.end, Vector2(0, -soft)],
				[r.position, Vector2(r.position.x, r.end.y), Vector2(soft, 0)], [Vector2(r.end.x, r.position.y), r.end, Vector2(-soft, 0)]]:
			draw_polygon(PackedVector2Array([q[0], q[1], q[1] + q[2], q[0] + q[2]]), PackedColorArray([Color(cloth, 0.92), Color(cloth, 0.92), none, none]))
		draw_rect(r.grow(3 * k), Color("6b4a22"), false, 4.0 * k)
		var open: bool = plate.left >= 0.0
		var line := Color(1.0, 0.95, 0.85, 0.16)
		for i in [1, 2]:                                         # the lines on the glass
			var x = r.position.x + r.size.x * i / 3.0
			var y = r.position.y + r.size.y * i / 3.0
			draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), line, 1.0 * k)
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), line, 1.0 * k)
		var c := r.get_center()
		var col := Color("f0c478") if plate.ready_ or open else Color(1, 1, 1, 0.55)
		var a := (22.0 if plate.ready_ or open else 30.0) * k
		for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var p: Vector2 = c + s * a
			draw_line(p, p - Vector2(s.x * a * 0.5, 0), col, 2.4 * k)
			draw_line(p, p - Vector2(0, s.y * a * 0.5), col, 2.4 * k)
		if plate._done >= 0.0:
			draw_rect(r, Color(cloth, clampf(1.0 - absf(plate._done - 0.12) * 2.2, 0.0, 1.0)))
		if not open:
			return
		var gap := 26.0 * k                                       # eight small lamps go out, one a second
		for i in 8:
			var p := Vector2(c.x + (i - 3.5) * gap, r.position.y - minf(24.0 * k, r.position.y * 0.45))
			var here := clampf(plate.left - (7 - i), 0.0, 1.0)
			draw_circle(p, 6.5 * k, Color("4a3520"))
			if here > 0.0:
				draw_circle(p, 6.5 * k * (0.55 + 0.45 * here), Color("f0c478"))

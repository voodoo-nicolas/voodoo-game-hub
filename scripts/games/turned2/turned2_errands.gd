extends RefCounted

## Turned (3D): the second half of the city (docs/turned2/CITY_SCRIPT.md, errands 6 to 11, and the pages, the moths, the tin soldiers):
## the toy maker's regiment, the photographer's plates, the widow's stone, the prompter at the Theatre Royal, the crate that ticks and
## the night-watchman's moths; and her own bedroom, where what she finds is hung up. turned2_city.gd owns it and asks it first.
## Where everything stands is in turned2_finds.gd, what it looks like in turned2_small.gd.

const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Finds = preload("res://scripts/games/turned2/turned2_finds.gd")
const Small = preload("res://scripts/games/turned2/turned2_small.gd")
const Plate = preload("res://scripts/games/turned2/turned2_plate.gd")

## Who has a place because of an errand: [spot, figure, name, how they stand, when, [hair, how tall, the colour their clothes are dyed]].
const MARKET := [
	["toymaker", "vendor", "toymaker", {}, "day", [Color(0.78, 0.76, 0.72), 0.94, Color(0.42, 0.52, 0.46)]],
	["photographer", "patron2", "photographer", {}, "day", [Color(0.05, 0.04, 0.035), 1.03, Color(0.72, 0.62, 0.86)]],
	["manager", "gent", "manager", {"clip": "Idle_FoldArms_Loop"}, "night", [Color(0.46, 0.44, 0.42), 0.97, Color(1.0, 0.62, 0.55)]],
	["watchman", "nightwatch", "watchman", {}, "night"],
]
const MOURNER := ["mourner", "widow", "mourner", {}, "day", [Color(0.80, 0.79, 0.77), 0.93, Color(0.80, 0.84, 0.95)]]
const DOCKER := ["crate_man", "docker", "docker", {"clip": "Idle_FoldArms_Loop"}, "night", [Color(0.42, 0.20, 0.08), 1.03, Color(0.80, 0.90, 1.05)]]
## The boards of the theatre stand inside it, behind the wall: nobody can go there, and only the prompter's camera sees them.
const BOARDS := Vector3(-54.6, 1.0, 34.0)
const BOX := Vector3(-54.05, 1.30, 34.0)
const CAST := {"harrow": [Vector3(-57.3, 1.0, 34.9), "gent", Color(0.70, 0.66, 0.62), Color(1.25, 0.55, 0.45)],
	"lady": [Vector3(-58.9, 2.0, 32.55), "parasol", Color(0.45, 0.45, 0.46), Color(0.80, 0.84, 0.92)], "locksmith": [Vector3(-57.1, 1.0, 31.5), "docker", Color(0.10, 0.07, 0.05), Color(1.0, 0.85, 0.65)]}
const ROW := Vector3(-26.55, 0.0, 13.18)      # the toy maker's table
const TRIPOD := Vector3(-19.2, 0.0, 36.75)

var world
var city
var plate
var on_stage := false
var heard := 0.0                       # how loud the clock in the crate is where she stands, 0..1
var _moths := {}                       # id -> {"node", "wings", "glint", "at", "n", "up", "fly", "t"}
var _row: Array = []
var _tripod: Node3D = null
var _set: Array = []
var _cast: Array = []
var _bird: Node3D = null
var _listened := {}
var _again := {}
var _tock := 0.0
var _slow := 0.0
var _widow_at := ""

func _init(p_world, p_city) -> void:
	world = p_world
	city = p_city
	plate = Plate.new(p_world)

func has(f: String) -> bool:
	return world.engine.has_flag(f)

func quest(id: String) -> String:
	return world.engine.quest(id)

# ---------------------------------------------------------------- coming and going

func clear() -> void:
	plate.stop()
	on_stage = false
	heard = 0.0
	_moths = {}
	_row = []
	_tripod = null
	_set = []
	_cast = []
	_bird = null
	_listened = {}
	_again = {}
	_widow_at = ""

## People for whom the market makes room (turned2_city.gd lets them come one by one).
func folk() -> Array:
	return MARKET

func fill() -> void:
	var id: String = world.area.id
	var open: bool = city.open()
	if id == "house":
		_hang()
		return
	if not id in ["street", "harbor"]:
		return
	for k in Finds.YAWS:
		if Finds.WHERE[k][0] == id:
			world.area.spots[k] = [Finds.WHERE[k][1], Finds.YAWS[k]]
	_put_pages(id)
	_put_soldiers(id)
	_put_moths(id)
	if id == "street" and open:
		if quest("stone").begins_with("done"):
			world.area.spots["mourner"] = _by_stone("hands")
		if not city.folk.on():
			city._come(MOURNER)
		for k in Finds.STONES:
			city._use("stone_" + str(k), Vector3(Finds.STONES[k], 0, -17.30), "read", 1.05, 0.85)
		for k in Finds.PLATES:
			var at: Vector3 = Finds.WHERE[Finds.PLATES[k].at][1]
			city._use("plate_" + str(k), at, "plate", 1.6, 1.15)
		_put_toys()
		_put_tripod()
	elif id == "harbor" and has("part3_over"):
		for w in world._npcs:                                   # (the others have gone home: they have families)
			if w.id == "":
				w.set_meta("when", "day")
		if not city.folk.on():
			city._come(DOCKER)
		var who = world.speaker("docker")
		if who != null:
			city._show(who, city._on_duty("night"))
		for k in Finds.CRATES:
			var at: Vector3 = Finds.CRATES[k][0]
			city._use("crate_" + str(k), at + Vector3(0, 0, 0.85 if at.z < 0.0 else -0.85), "ear", 1.25, 0.95)

## Which of the loose pieces of a place are there now (turned2_town.gd).
func shown() -> Dictionary:
	return {"crate_ticks": not quest("crate").begins_with("done")}

func _by_stone(k: String) -> Array:
	return [Vector3(float(Finds.STONES[k]) - 0.72, 0, -17.05), PI * 0.86]

## Whoever stands in for somebody else is dyed another colour (turned2_mats.gd, CLOTH).
static func dye(w, q: Array) -> void:
	if q.size() > 2:
		w.who.cloth.set_shader_parameter("dye", Vector3(q[2].r, q[2].g, q[2].b))

# ---------------------------------------------------------------- what lies about

func _put_pages(place: String) -> void:
	var i := 0
	for k in Finds.PAGES:
		i += 1
		var q: Array = Finds.PAGES[k]
		var key := "page:" + str(k)
		if q[0] != place or key in world.engine.found:
			continue
		var n: Node3D = Small.page(i)
		n.position = Vector3(q[1].x, world.area.ground(q[1]) + 0.010, q[1].z)
		n.rotation.y = q[2]
		city._lay_down(key, n, 0.13)
		city._use(key, q[1], "pick", 1.0, 0.05)

func _put_soldiers(place: String) -> void:
	for k in Finds.SOLDIERS:
		var q: Array = Finds.SOLDIERS[k]
		var key := "soldier:" + str(k)
		if q[0] != place or key in world.engine.found:
			continue
		var n: Node3D = Small.soldier("bent" if k == "quartermaster" else "")
		n.position = q[1]
		n.rotation.y = q[2]
		n.scale = Vector3.ONE * 1.18
		city._lay_down(key, n, 0.13)
		var at: Vector3 = _stand_near(q[1])
		city._use(key, at, "pick", 1.15, 0.0)
		world.area.extra.back()["mark"] = q[1] + Vector3(0, 0.12, 0)

## Where she stands to reach a thing on a table, a rail or a step.
func _stand_near(p: Vector3) -> Vector3:
	var at := Vector3(p.x, 0, p.z)
	if p.y < 0.2 and world.area.is_free(at, 0.30):
		return at
	for r in [0.45, 0.6, 0.75, 0.9, 1.05]:
		for i in 12:
			var a := TAU * i / 12.0
			var q = at + Vector3(sin(a), 0, cos(a)) * r
			if world.area.bounds.has_point(q + Vector3(0, 0.6, 0)) and world.area.is_free(q, 0.31):
				return q
	return at

func _put_moths(place: String) -> void:
	var no := -1
	for k in Finds.MOTHS:
		no += 1
		var q: Array = Finds.MOTHS[k]
		if q[0] != place:
			continue
		var m: Array = Small.moth(k, no)
		var n: Node3D = m[0]
		var out: Vector3 = q[2]
		var flat := out.y > 0.5                                  # (on an apple she lies)
		var z := out.normalized()
		var x := Vector3.UP.cross(z).normalized() if not flat else Vector3.RIGHT
		n.basis = Basis(x, z.cross(x), z)
		var on_post: bool = not flat and k != "clothes"
		n.position = q[1] + Vector3(0, world.area.ground(Vector3(q[1].x, 0, q[1].z)) if on_post else 0.0, 0) + z * (Finds.POST + 0.012 if on_post else 0.012)
		world.extras.put(n)
		var key := "moth:" + str(k)
		var g: MeshInstance3D = null
		if not key in world.engine.found:
			g = city._mote(n.position + z * 0.10)
			world.extras.put(g)
		_moths[key] = {"node": n, "wings": [m[1], m[2]], "glint": g, "at": n.position, "z": z, "up": float(q[3]), "basis": n.basis, "fly": 1.0 if key in world.engine.found else 0.0, "t": randf() * 9.0}
		city._use(key, _stand_near(Vector3(q[1].x, 1.0, q[1].z)) if not on_post else q[1] * Vector3(1, 0, 1) + z * 0.55, "look", 1.25, 0.0)
		world.area.extra.back()["mark"] = n.position + z * 0.02

func _put_toys() -> void:
	var n: Node3D = Small.toys()
	n.position = ROW + Vector3(0, world.area.ground(ROW), 0)
	world.extras.put(n)
	_solid(n.position + Vector3(0, 0.5, 0), Vector3(1.10, 1.0, 0.50))
	if quest("soldiers").begins_with("done"):
		_line_up()

func _put_tripod() -> void:
	_tripod = Small.camera()
	_tripod.position = TRIPOD + Vector3(0, world.area.ground(TRIPOD), 0)
	_tripod.rotation.y = -PI * 0.5
	_tripod.visible = quest("plates") != "go"
	world.extras.put(_tripod)
	_solid(_tripod.position + Vector3(0, 0.6, 0), Vector3(0.62, 1.2, 0.62))

func _solid(at: Vector3, s: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var f := BoxShape3D.new()
	f.size = s
	c.shape = f
	b.add_child(c)
	b.position = at
	world.extras.put(b)

## The nine of them on the toy maker's table, and the drummer before them.
func _line_up() -> void:
	for n in _row:
		if is_instance_valid(n):
			n.queue_free()
	_row = []
	var y: float = world.area.ground(ROW) + 0.741
	for i in 10:
		if i == 0 and has("kept_drummer") or i == 6 and has("kept_bent"):
			continue
		var n: Node3D = Small.soldier("drum" if i == 0 else ("bent" if i == 6 else ""))
		n.position = ROW + Vector3(-0.27 + i * 0.062, y, 0.03) if i > 0 else ROW + Vector3(0.03, y, 0.15)
		n.scale = Vector3.ONE * 1.18
		world.extras.put(n)
		_row.append(n)

# ---------------------------------------------------------------- what can be touched

## 1 = she cannot touch it now, 0 = she can, -1 = none of mine.
func hidden(iid: String) -> int:
	if iid.begins_with("page:") or iid.begins_with("soldier:"):
		return 1 if iid in world.engine.found else 0
	if iid.begins_with("moth:"):
		return 1 if not city.dark() or iid in world.engine.found and _again.has(iid) else 0
	if iid.begins_with("plate_"):
		return 0 if quest("plates") == "go" and not has(iid) and not city.dark() else 1
	if iid.begins_with("stone_"):
		return 0 if quest("stone") == "" and not has("stones_read") or quest("stone") == "go" and not city.dark() else 1
	if iid.begins_with("crate_"):
		return 0 if quest("crate") == "go" and city.dark() else 1
	return -1

func interact(iid: String) -> bool:
	var what := iid.get_slice("_", 1)
	if iid.begins_with("page:"):
		city._pick(iid)
		_counted()
	elif iid.begins_with("soldier:"):
		var q: Array = Finds.SOLDIERS[iid.get_slice(":", 1)]
		var there: Node3D = Small.soldier("bent" if iid.ends_with("quartermaster") else "")      # he stands there until she has looked at him
		there.position = q[1]
		there.rotation.y = q[2]
		there.scale = Vector3.ONE * 1.18
		world.extras.put(there)
		city._pick(iid)
		_counted()
		_still(_eye_for(q[1], q[2]), q[1] + Vector3(0, 0.055, 0), 30.0, there.queue_free)
	elif iid.begins_with("moth:"):
		if iid in world.engine.found:
			_again[iid] = true
			city._say_line("sY_71")
		else:
			var m: Dictionary = _moths[iid]
			if m.glint != null and is_instance_valid(m.glint):
				m.glint.queue_free()
			m.glint = null
			_again[iid] = true
			city._pick(iid)
			_counted()
			var z: Vector3 = m.z
			var from: Vector3 = (m.at as Vector3) + z * 0.44 + (Vector3.UP * 0.05 if absf(z.y) < 0.5 else Vector3(0.10, 0.10, 0.24)) + z.cross(Vector3.UP) * 0.09
			_still(from, m.at, 34.0, _fly_up.bind(m))
	elif iid.begins_with("plate_"):
		plate.begin(what)
	elif iid.begins_with("stone_"):
		if quest("stone") != "go":
			world.engine.set_flag("stones_read")
			city._say_line("sY_70")
		elif what == "lamb":
			city._say_line("sQ8_6")
		else:
			world.start_dialogue("q_stone_" + what)
	elif iid.begins_with("crate_"):
		_listened[what] = true
		if what == "ticks":
			world.start_dialogue("q_crate_ticks")
		else:
			TSfx.play(world, "cloth", -10.0)
			city._say_line(Finds.CRATE_LINES[what])
	else:
		return false
	return true

func _fly_up(m: Dictionary) -> void:
	m.fly = 0.001
	TSfx.play(world, "wings", -20.0, 2.4)

## Before him, a little above, and never inside a wall.
func _eye_for(p: Vector3, yaw: float) -> Vector3:
	var best := p + Vector3(sin(yaw), 0, cos(yaw)) * 0.42 + Vector3(0, 0.23, 0)
	var her: Vector3 = world.player.position + Vector3(0, 1.0, 0)
	for a in [0.35, -0.35, 0.8, -0.8, 1.4, -1.4]:
		var q := p + Vector3(sin(yaw + a), 0, cos(yaw + a)) * 0.44 + Vector3(0, 0.23, 0)
		var see := PhysicsRayQueryParameters3D.create(her, q, 1)
		if world.get_world_3d().direct_space_state.intersect_ray(see).is_empty():
			return q
	return best

# ---------------------------------------------------------------- a look at a small thing

var _still_t := 0.0
var _still_then := Callable()

## The view goes right up to it for as long as she reads (A, or a step, ends it).
func _still(from: Vector3, to: Vector3, fov: float, then: Callable) -> void:
	world.mode = "still"
	world.halt()
	world.rig._cut(from, to, fov, 0.02)
	world.rig._shot["fixed"] = true
	world.rig._shot["hide"] = true
	world.hud.prompt_at = Vector3.INF
	world.hud.a_label = ""
	_still_t = 0.0
	_still_then = then

func tick_still(dt: float) -> void:
	_still_t += dt
	world.hud.a_label = "ok" if _still_t > 1.4 else ""
	world.hud.a_active = _still_t > 1.4
	if _still_t > 1.4 and (world._input_dir() as Vector2).length() > 0.3 or _still_t > 3.0 and not world.hud.caption_busy() and city._lines.is_empty() or _still_t > 14.0:
		still_over()

func still_over() -> void:
	if world.mode != "still" or _still_t < 0.7:
		return
	world.mode = "play"
	world.hud.a_label = ""
	world.rig.free_look()
	if _still_then.is_valid():
		_still_then.call()
	_still_then = Callable()

## All nine, or all eight: back to whoever asked.
func _counted() -> void:
	for q in [["soldiers", "soldier"], ["moths", "moth"]]:
		if quest(q[0]) == "go" and world.engine.found_of(q[1]) >= city.total(q[1]):
			city.moved(q[0], "then")

func plate_taken(id: String) -> void:
	world.engine.set_flag("plate_" + id)
	var line: String = Finds.PLATES[id].line
	if Finds.PLATES.keys().all(func(k): return has("plate_" + str(k))):
		city.moved("plates", "then")
	else:
		city.noted()
	city._say_line(line)
	world.save_game()

# ---------------------------------------------------------------- talking

func talk(n) -> bool:
	match n.id:
		"toymaker":
			match quest("soldiers"):
				"":
					return world.start_dialogue("q_soldiers")
				"go":
					return _line(n, "sQ6_3")
				"then":
					return world.start_dialogue("q_soldiers_back")
		"photographer":
			match quest("plates"):
				"":
					return world.start_dialogue("q_plates")
				"go":
					return _line(n, "sQ7_4")
				"then":
					return world.start_dialogue("q_plates_back")
		"mourner":
			match quest("stone"):
				"":
					return world.start_dialogue("q_stone")
				"go":
					return _line(n, "sQ8_4")
		"manager":
			match quest("prompter"):
				"":
					return world.start_dialogue("q_prompter")
				"go":
					return world.start_dialogue("q_prompter_again")
		"docker":
			match quest("crate"):
				"":
					return world.start_dialogue("q_crate")
				"go":
					return _line(n, "sQ10_4")
		"watchman":
			match quest("moths"):
				"":
					return world.start_dialogue("q_moths")
				"go":
					return _line(n, "sQ11_4")
				"then":
					return world.start_dialogue("q_moths_back")
		_:
			return false
	return city._word(n, n.id)

## What they said when they asked her, once more.
func _line(n, id: String) -> bool:
	n.talk_to(world.player.position)
	city._say_line(id, n.id)
	return true

func before_scene(id: String) -> void:
	match id:
		"q_soldiers_back", "q_plates_back":
			city._before(world.speaker("toymaker" if id == "q_soldiers_back" else "photographer"), 1.25)
		"q_stone_ship", "q_stone_anchor", "q_stone_column", "q_stone_hands":
			var x: float = Finds.STONES[id.trim_prefix("q_stone_")]
			var at := Vector3(x + 0.34, 0, -16.95)
			at.y = world.area.ground(at)
			world.player.put(at, atan2(x - at.x, Finds.ROW_Z - at.z))
		"q_crate_ticks":
			var c: Vector3 = Finds.CRATES.ticks[0]
			var at := c + Vector3(0.10, 0, 1.0)
			at.y = world.area.ground(at)
			world.player.put(at, PI)

func after_scene(id: String) -> void:
	match id:
		"q_soldiers", "q_moths":
			_counted()
		"q_soldiers_back":
			for i in _row.size():                                    # the one she keeps is not on his table any more
				if _row.size() == 10 and (i == 0 and has("kept_drummer") or i == 6 and has("kept_bent")):
					_row[i].visible = false
		"q_plates_back":
			if quest("plates") == "done":
				city.noted()
		"q_prompter", "q_prompter_again":
			if on_stage:
				_strike()
			if quest("prompter").begins_with("done"):
				var it: Dictionary = Text.PAGES["last"]
				city._lines.append(["%s (%d / %d). %s" % [world.tr(str(it.name)), world.engine.found_of("page"), city.total("page"), world.tr(str(it.text))], ""])
				if world.engine.found_of("page") == city.total("page"):
					city._lines.append([Text.DIALOGUE["sP_11"], ""])
		"q_crate_ticks":
			if _bird != null and is_instance_valid(_bird):
				_bird.queue_free()
			_bird = null
			world.player.who.hold("hand_r", null)
			world.player.who.reach("hand_r", null)
			city.act.things()

# ---------------------------------------------------------------- the scenes

## A `stage:` event. True: it was one of mine. now: at once, because a saved game goes on here.
func stage(n: String, now: bool) -> bool:
	match n:
		"takes_camera", "gives_camera":
			if _tripod != null and is_instance_valid(_tripod):
				_tripod.visible = n == "gives_camera"
			if not now:
				TSfx.play(world, "cloth", -6.0)
		"portrait":
			_portrait(now)
		"row":
			_line_up()
		"row_falls":
			for i in _row.size():
				var s: Node3D = _row[i]
				if now:
					s.rotation.x = PI * 0.5
					continue
				var tw := s.create_tween()
				tw.tween_interval(0.5 + i * 0.13)
				tw.tween_property(s, "rotation:x", PI * 0.5, 0.20).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				tw.tween_callback(TSfx.play.bind(world, "tick", -9.0, 0.7 + 0.05 * i))
		"widow_comes":
			var w = world.speaker("mourner")
			if w != null:
				var k: String = str(world.dlg.scene_id).trim_prefix("q_stone_")
				if Finds.STONES.has(k):
					world.area.spots["mourner"] = _by_stone(k)
				var q: Array = world.area.spots["mourner"]
				w.put(Vector3(q[0].x, world.area.ground(q[0]), q[0].z), q[1])
				city._show(w, true)
				if not now:
					city.act.blink()
		"box_in":
			_build(now)
		"box_out":
			_strike()
			if not now:
				city.act.blink()
		"laugh", "applause":
			if not now:
				TSfx.play(world, n, -5.0 if n == "laugh" else -3.0)
		"cuckoo":
			_cuckoo(now)
		"to_docker":
			var w = world.speaker("docker")
			if w != null:
				w.yaw = w._home
				w.rotation.y = w._home
				var to: Vector3 = w.position + w.ahead() * 1.45
				to.y = world.area.ground(to)
				world.player.put(to, w._home + PI)
				if world.area.things.has("crate_ticks"):
					world.area.things["crate_ticks"].visible = false
				if not now:
					city.act.blink()
		"docker_near":
			var w = world.speaker("docker")
			if w != null and w.position.distance_to(world.player.position) > 3.0:
				var p = world.player
				var at: Vector3 = p.position + Vector3(-1.15, 0, 0.75)
				at.y = world.area.ground(at)
				w.put(at, 0.0)
				w.face(p.position)
				if not now:
					city.act.blink()
		_:
			return false
	return true

func _portrait(now: bool) -> void:
	if now:
		return
	var p = world.player
	var f: Vector3 = p.ahead()
	var head: Vector3 = p.who.head()
	world.rig._cut(head + f * 1.30 + f.cross(Vector3.UP) * 0.24 + Vector3(0, 0.02, 0), head - Vector3(0, 0.13, 0), 38.0, 0.0)
	world.rig._shot["fixed"] = true
	city.act.picture = "portrait"
	p.who.look(world.rig.cam.position)
	TSfx.play(world, "shutter", -2.0)
	world._after(0.45, _portrait_taken)

func _portrait_taken() -> void:
	Plate.keep(world, "portrait", 0.82, 0.78)
	TSfx.play(world, "shutter", -2.0, 0.92)
	city.act.blink()

func _cuckoo(now: bool) -> void:
	_bird = Small.cuckoo()
	if has("crate_carried"):
		var w = world.speaker("docker")
		_bird.scale = Vector3.ONE * 0.9
		var f: Vector3 = world.player.ahead()
		_bird.position = world.player.position + f * 0.62 + Vector3(0, 1.10, 0)
		_bird.rotation.y = atan2(-f.x, -f.z) if w == null else world.player.yaw
		world.player.who.reach("hand_r", Vector3(-0.10, 1.13, 0.48), 0.2)
		world.player.who.reach("hand_l", Vector3(0.10, 1.13, 0.48), 0.2)
	else:
		var c: Vector3 = Finds.CRATES.ticks[0]
		_bird.position = c + Vector3(0.02, 0.98 + world.area.ground(c), 0.14)
		_bird.rotation.y = 0.15
	world.extras.put(_bird)
	if not now:
		TSfx.play(world, "cuckoo", -4.0)

# ---------------------------------------------------------------- in the prompter's box

func _build(now: bool) -> void:
	if on_stage:
		return
	on_stage = true
	for m in Small.stage():
		m.position = BOARDS
		world.extras.put(m)
		_set.append(m)
	for q in [[Vector3(-0.30, 0.45, -1.9), Color(1.0, 0.74, 0.44), 1.7, 9.0], [Vector3(-0.30, 0.45, 1.9), Color(1.0, 0.74, 0.44), 1.7, 9.0], [Vector3(-2.95, 0.95, 2.45), Color(1.0, 0.70, 0.36), 0.6, 4.0],
			[Vector3(-3.4, 4.0, -0.4), Color(0.70, 0.78, 1.0), 1.3, 8.0]]:
		_set.append(city.act._light(BOARDS + q[0], q[1], q[2], q[3]))
	for k in CAST:
		var q: Array = CAST[k]
		world.area.spots["cast_" + str(k)] = [q[0], PI * 0.5]
		var w = world._someone("cast_" + str(k), q[1], k, {})
		w.collision_layer = 0
		w.who.hair.set_shader_parameter("tone", q[2])
		dye(w, [null, null, q[3]])
		w.who._root.scale *= 0.98
		if k == "lady":                                           # grey from head to foot
			w.who.cloth.set_shader_parameter("grey", 1.0)
			w.who.skin.set_shader_parameter("pale", 0.50)
			w.who.drop("hand_r")
		if k == "harrow":
			w.who.hold("hand_l", world.extras.thing("lamp"))
		w.set_meta("cast", true)
		_cast.append(w)
	if not now:
		city.act.blink()
		TSfx.play(world, "whoosh", -14.0, 0.7)

## The curtain: they go home, and so do the boards.
func _strike() -> void:
	on_stage = false
	for n in _set:
		if is_instance_valid(n):
			n.queue_free()
	_set = []
	for w in _cast:
		world._npcs.erase(w)
		if is_instance_valid(w):
			w.queue_free()
	_cast = []
	city.act.picture = ""

## The pictures of my scenes: [from, to, how wide, how fast it comes nearer], [] = the camera's own rules.
func shot(scene: String, node: String, spk: String) -> Array:
	if on_stage:
		match spk:
			"harrow", "lady", "locksmith":
				var w = world.speaker(spk)
				var h: Vector3 = w.position + Vector3(0, 1.45, 0)
				return ["box_" + spk, BOX + Vector3(0, 0.02, {"harrow": 0.30, "lady": 0.45, "locksmith": 0.10}[spk]), h - Vector3(0, 0.22, 0), {"harrow": 34.0, "lady": 28.0, "locksmith": 32.0}[spk], 0.05]
			"manager":
				return []
		return ["box", BOX, BOARDS + Vector3(-4.0, 1.32, 0.0), 66.0, 0.04]
	if scene == "q_prompter" and node == "n8" or scene == "q_prompter_again" and node == "n8":
		return ["box", BOX, BOARDS + Vector3(-4.0, 1.32, 0.0), 66.0, 0.04]
	if scene == "q_soldiers_back" and node in ["n5", "n6", "c1"]:
		var t: Vector3 = ROW + Vector3(0.02, 0.79 + world.area.ground(ROW), 0.05)
		return ["row", t + Vector3(0.30, 0.24, 0.62), t, 40.0, 0.10]
	if scene.begins_with("q_stone_") and node in ["n5", "n7", "n8", "n9", "c1"]:
		var x: float = Finds.STONES[scene.trim_prefix("q_stone_")]
		var g: float = world.area.ground(Vector3(x, 0, -17.0))
		return ["stone", Vector3(x - 0.42, g + 1.22, Finds.ROW_Z + 1.55), Vector3(x, g + 0.74, Finds.ROW_Z), 42.0, 0.14]
	if scene == "q_stone_hands" and node in ["n16", "n17", "n18", "n19"]:
		var x: float = Finds.STONES.hands
		var g: float = world.area.ground(Vector3(x, 0, -17.0))
		if node == "n16":
			return ["sleeves", Vector3(x + 0.10, g + 0.96, Finds.ROW_Z + 0.95), Vector3(x, g + 0.80, Finds.ROW_Z), 34.0, 0.08]
		return ["widow", Vector3(x + 1.5, g + 1.50, Finds.ROW_Z + 3.3), Vector3(x - 0.35, g + 0.95, Finds.ROW_Z + 0.5), 42.0, 0.06]
	if scene == "q_crate_ticks" and node in ["n10", "c1", "n12"]:
		var c: Vector3 = Finds.CRATES.ticks[0] + Vector3(0, world.area.ground(Finds.CRATES.ticks[0]), 0)
		if node == "n12":
			return ["bird", c + Vector3(0.30, 1.28, 0.95), c + Vector3(0.02, 1.09, 0.14), 34.0, 0.10]
		return ["crate", c + Vector3(1.45, 1.35, 1.75), c + Vector3(0, 0.72, 0.15), 46.0, 0.10]
	if scene == "q_crate_ticks" and node == "n15" and _bird != null and is_instance_valid(_bird):
		var f: Vector3 = world.player.ahead()
		return ["bird_held", _bird.position + f * 0.85 + f.cross(Vector3.UP) * 0.42 + Vector3(0, 0.26, 0), _bird.position + Vector3(0, 0.10, 0), 42.0, 0.08]
	if scene == "q_moths_back" and node in ["n8", "n9", "n10"]:
		return ["lamp_up", Vector3(-22.9, 1.55, 38.3), Vector3(-20.6, 3.05, 40.2), 40.0, 0.10]
	return []

# ---------------------------------------------------------------- where an errand goes on

## Every errand that is on, as a list of places: [place, Vector3]. all = also what has to wait for another hour (the map shows it).
func groups(all: bool) -> Array:
	var out: Array = []
	var night: bool = city.dark()
	var by_day: bool = all or not night
	var by_night: bool = all or night
	match quest("soldiers"):
		"go":
			out.append(_left(Finds.SOLDIERS, "soldier"))
		"then":
			if by_day:
				out.append([Finds.WHERE.toymaker])
	match quest("plates"):
		"go":
			if by_day:
				var g: Array = []
				for k in Finds.PLATES:
					if not has("plate_" + str(k)):
						g.append(Finds.WHERE[Finds.PLATES[k].at])
				out.append(g)
		"then":
			if by_day:
				out.append([Finds.WHERE.photographer])
	if quest("stone") == "go" and by_day:
		out.append([Finds.WHERE.stones])
	if quest("prompter") == "go" and by_night:
		out.append([Finds.WHERE.manager])
	if quest("crate") == "go" and by_night:
		var g: Array = []
		for k in Finds.CRATES:
			if not _listened.has(k) or k == "ticks":
				g.append(["harbor", Finds.CRATES[k][0]])
		out.append([["harbor", (Finds.CRATES.pans[0] as Vector3)]] if world.area.id != "harbor" else g)
	match quest("moths"):
		"go":
			if by_night:
				out.append(_left(Finds.MOTHS, "moth"))
		"then":
			if by_night:
				out.append([Finds.WHERE.watchman])
	return out

func _left(all: Dictionary, kind: String) -> Array:
	var g: Array = []
	for k in all:
		if not (kind + ":" + str(k)) in world.engine.found:
			g.append([all[k][0], all[k][1] * Vector3(1, 0, 1)])
	return g

## Who would have something for her, and is there now.
func asks() -> Array:
	var out: Array = []
	for q in [["soldiers", "toymaker", false], ["plates", "photographer", false], ["stone", "mourner", false], ["prompter", "manager", true], ["moths", "watchman", true], ["crate", "crate_man", true]]:
		if quest(q[0]) == "" and city.dark() == q[2] and (q[0] != "crate" or has("part3_over")):
			out.append(Finds.WHERE[q[1]])
	return out

# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	if plate.on and world.mode != "plate":
		plate.stop()
	if world.area == null or not world.area.id in ["street", "harbor"]:
		return
	var night: bool = city.dark()
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.25
		if world.area.id == "harbor":
			_harbour_hours()
	_tick_moths(dt, night)
	_tick_crate(dt, night)

func _harbour_hours() -> void:
	if city.folk.on():
		return
	for w in world._npcs:
		if not w.has_meta("when"):
			continue
		var on: bool = city._on_duty(str(w.get_meta("when")))
		if on != w.visible and (world._t < 2.0 or not world.rig.cam.is_position_in_frustum(w.position + Vector3(0, 1, 0)) or w.position.distance_to(world.player.position) > 16.0):
			city._show(w, on)

func _tick_moths(dt: float, night: bool) -> void:
	var her: Vector3 = world.player.position
	for key in _moths:
		var m: Dictionary = _moths[key]
		var n: Node3D = m.node
		if not is_instance_valid(n):
			continue
		var far: float = (m.at as Vector3).distance_to(her)
		var on: bool = night and far < 18.0 and city._seen_side(m.at)
		n.visible = on
		if m.glint != null and is_instance_valid(m.glint):
			m.glint.visible = on and far < 13.0
		if not on:
			continue
		m.t += dt
		var flap := 0.10 + 0.07 * sin(m.t * 1.7)                    # she sits, and trembles now and then
		if fmod(m.t, 6.0) < 0.7:
			flap = 0.30 + 0.28 * sin(m.t * 46.0)
		if m.fly > 0.0:
			m.fly = minf(m.fly + dt * 0.45, 1.0)
			var a: float = m.t * 2.6
			var r := 0.34 + 0.12 * sin(m.t * 1.9)
			var round_: Vector3 = (m.at as Vector3) - (m.z as Vector3) * (Finds.POST if absf(m.z.y) < 0.5 else 0.0) + Vector3(sin(a) * r, m.up + 0.13 * sin(m.t * 3.7), cos(a) * r)
			n.position = (m.at as Vector3).lerp(round_, smoothstep(0.0, 1.0, m.fly))
			n.basis = Basis(Vector3.UP, a + PI * 0.5) * Basis(Vector3.RIGHT, -1.2 + 0.3 * sin(m.t * 5.0))
			flap = 0.75 * sin(m.t * 52.0)
		m.wings[0].rotation.y = flap
		m.wings[1].rotation.y = -flap

## The nearer she is, the louder it ticks, and the ring on the screen beats with it: nobody has to hear it.
func _tick_crate(dt: float, night: bool) -> void:
	heard = 0.0
	if world.area.id != "harbor" or quest("crate") != "go" or not night or world.mode != "play":
		return
	var d: float = (Finds.CRATES.ticks[0] as Vector3).distance_to(world.player.position)
	heard = pow(clampf(1.0 - (d - 1.0) / 30.0, 0.0, 1.0), 1.7)
	_tock -= dt
	if _tock <= 0.0 and heard > 0.01:
		_tock = 0.92
		TSfx.play(world, "tick", lerpf(-30.0, -1.0, heard), 0.86)
		world.hud.beat(heard)

# ---------------------------------------------------------------- her bedroom fills up

const WALNUT := Color(0.26, 0.15, 0.09)
const CREAM := Color(0.82, 0.76, 0.62)

func _hang() -> void:
	var e = world.engine
	if e.found.is_empty() and not e.quest_done("plates"):
		return
	var x = world.extras
	var west := Basis(Vector3.UP, PI * 0.5)
	var east := Basis(Vector3.UP, -PI * 0.5)
	var south := Basis(Vector3.UP, PI)
	if e.found_of("flower") > 0:                               # the pressed flowers, by the bed
		var at := Transform3D(west, Vector3(0.012, 1.62, 4.18))
		_frame(at, 1.16, 0.84, CREAM)
		var i := 0
		for k in Text.PRESSED:
			if "flower:" + str(k) in e.found:
				var q: Array = city.look_of_flower(k)
				var n: Node3D = city._pressed(q[0], q[1], q[2])
				n.transform = at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.42 + (i % 4) * 0.28, 0.27 - (i / 4) * 0.27, 0.014))
				x.put(n)
			i += 1
	if e.found_of("moth") > 0:                                 # what she remembers of the moths, between the windows
		var at := Transform3D(south, Vector3(2.80, 1.66, 5.188))
		_frame(at, 0.62, 0.94, Color(0.76, 0.72, 0.62))
		var i := 0
		for k in Finds.MOTHS:
			if "moth:" + str(k) in e.found:
				var m: Array = Small.moth(k, i)
				var n: Node3D = m[0]
				n.transform = at * Transform3D(Basis(), Vector3(-0.145 + (i % 2) * 0.29, 0.34 - (i / 2) * 0.225, 0.020))
				m[1].rotation.y = 0.14
				m[2].rotation.y = -0.14
				x.put(n)
			i += 1
	if e.found_of("cutting") > 0:                              # the cuttings, pinned up by the washstand
		var i := 0
		for k in Text.CUTTINGS:
			if "cutting:" + str(k) in e.found:
				var n: Node3D = x.thing("cutting")
				n.transform = Transform3D(Basis(Vector3.BACK, 0.10 * sin(i * 2.3)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.50 + (i % 4) * 0.27, 1.84 - (i / 4) * 0.32, 0.012))
				x.put(n)
			i += 1
	var row: Array = []                                        # the photographs
	for k in ["tower", "barge", "church"]:
		if has("plate_" + k) and e.quest_done("plates"):
			row.append(k)
	for i in row.size():
		_photo(row[i], Transform3D(Basis(), Vector3(2.68, 2.02 - i * 0.30, 0.006)), Vector2(0.28, 0.21))
	if has("portrait") and e.quest_done("plates"):
		_photo("portrait", Transform3D(east, Vector3(5.588, 1.62, 1.30)), Vector2(0.30, 0.385))
	var kept: bool = has("kept_drummer") or has("kept_bent")
	if kept or e.found_of("page") > 0 or e.found_of("soldier") > 0:         # a shelf by the door
		var s = Small._new()
		s.box(Vector3(5.515, 1.36, 4.52), Vector3(0.17, 0.024, 0.78), WALNUT)
		for z in [4.22, 4.82]:
			s.box(Vector3(5.56, 1.30, z), Vector3(0.07, 0.11, 0.022), WALNUT.darkened(0.2))
		x.put(s.make(0.5))
		var pages: int = e.found_of("page")
		if pages > 0:                                           # the penny dreadful: thicker with every page, and with a ribbon at the end
			var b = Small._new()
			var h := 0.004 + 0.0028 * pages
			b.box(Vector3(0, h * 0.5, 0), Vector3(0.150, h, 0.210), Color(0.84, 0.77, 0.60))
			if pages >= city.total("page"):
				b.box(Vector3(0, h + 0.002, 0), Vector3(0.156, 0.004, 0.216), Color(0.32, 0.33, 0.36))
				b.box(Vector3(0, h + 0.0045, 0), Vector3(0.158, 0.002, 0.018), Color(0.56, 0.06, 0.08))
			var n: Node3D = b.make(0.9)
			n.position = Vector3(5.515, 1.373, 4.72)
			n.rotation.y = 0.12
			x.put(n)
		if kept or not e.quest("soldiers") in ["", "go", "then"]:
			var n: Node3D = Small.soldier("drum" if has("kept_drummer") else "bent")
			n.position = Vector3(5.50, 1.373, 4.30)
			n.rotation.y = -PI * 0.5
			n.scale = Vector3.ONE * 1.3
			x.put(n)
		elif e.found_of("soldier") > 0:                         # until he gets them back they stand here
			for i in e.found_of("soldier"):
				var n: Node3D = Small.soldier("")
				n.position = Vector3(5.485 + 0.045 * (i % 2), 1.373, 4.19 + i * 0.043)
				n.rotation.y = -PI * 0.5
				n.scale = Vector3.ONE * 1.18
				x.put(n)
	if e.found_of("cat") >= city.total("cat") and e.path != "embrace":      # somebody has talked about it
		var c: Dictionary = city._cat("", [Vector3(1.55, 0.0, 5.24), PI, Color(0.045, 0.040, 0.042)])
		(c.node as Node3D).position = Vector3(1.55, 0.745, 5.26)
	if not has("shelf_seen") and not world.dlg.active:
		e.set_flag("shelf_seen")
		city._lines.append([Text.DIALOGUE["sY_72"], ""])

func _frame(at: Transform3D, w: float, h: float, sheet: Color) -> void:
	var n: Node3D = Small.frame(w, h, WALNUT, sheet)
	n.transform = at
	world.extras.put(n)

func _photo(id: String, at: Transform3D, s: Vector2) -> void:
	var n: Node3D = Small.frame(s.x + 0.05, s.y + 0.05, WALNUT, Color(0.80, 0.75, 0.64), 0.018)
	n.transform = at
	world.extras.put(n)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = s
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = Plate.picture(id)
	m.albedo_color = Plate.SEPIA
	m.roughness = 0.4
	mi.material_override = m
	mi.transform = at * Transform3D(Basis(), Vector3(0, 0, 0.014))
	world.extras.put(mi)

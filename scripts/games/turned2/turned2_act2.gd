extends RefCounted

## Turned (3D), phase 1 of the big game: from the house in the vines to the greenhouse (docs/turned2/PHASE1_SCRIPT.md).
## turned2_world.gd plays the places, the walking and the scenes; what only this part of the story needs lives here:
## who stands where, what each thing you touch does, the pictures of the scenes and the `stage:` events of
## turned2_dialogues.json. The minute in which she listens to the wounded man is turned2_gaze.gd.
##
## Every stage does its work at once and may be done twice: Resume in the middle of a scene plays the stages up to
## the line she had reached again (replay()).

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Tunnels = preload("res://scripts/games/turned2/turned2_tunnels.gd")
const Gaze = preload("res://scripts/games/turned2/turned2_gaze.gd")

const PLACES := ["priest_house", "greenhouse"]        # planned by turned2_act2_rooms.gd
const RED := Color(0.20, 0.004, 0.008)

var world                            # turned2_world.gd
var gaze
var _door_open := false              # the door of the house in the vines
var _bundle := ""                    # "", "shut", "open": the watch on the old man's table
var _watch: Node3D = null            # ... lying in the open cloth
var _drop := false                   # the drop on his floor
var _in_bed := false
var _to_gaze := false                # the scene that is running ends in turned2_gaze.gd
var _say: Array = []                 # thoughts that wait for the one before them
var _dark := 0.0                     # the feeding: 0 seeing ... 1 nothing
var _dark_to := 0.0
var _dark_rate := 1.0
var picture := ""                    # the picture of its own that is on now (PICTURES), "" = the camera chooses

func _init(p_world) -> void:
	world = p_world
	gaze = Gaze.new(p_world)

func has(f: String) -> bool:
	return world.engine.has_flag(f)

func mission() -> String:
	return world.engine.mission

func chosen() -> bool:
	return world.engine.path != ""

# ---------------------------------------------------------------- people and things

## A place has been built (or come back to): nothing of the last one is left.
func clear() -> void:
	_sq = []
	_door_open = false
	_bundle = ""
	_drop = false
	_in_bed = false
	_to_gaze = false
	_say = []
	_dark = 0.0
	_dark_to = 0.0
	gaze.stop()

## Puts the people of this part of the story in their places. True: the place needs nobody else.
func people() -> bool:
	match world.area.id:
		"priest_house":
			_watch = world.extras.thing("watch_back")
			_watch.transform = Transform3D(Basis(Vector3.UP, 0.25), Vector3(2.52, 0.7655, 2.42))
			world.extras.put(_watch)
			_light(world.area.spots["drip"][0] + Vector3(0.30, 0.55, 0.25), Color(1.0, 0.62, 0.32), 0.5, 1.1)      # where the drop falls
			world._someone("oldman_dusk" if has("slept_there") else "oldman", "oldman", "oldman", {"stare": true, "knows": 2})
			if not has("met_old_man"):
				var v = world._someone("visitor", "owner", "shopkeeper", {"stare": true, "knows": 2})
				v.who.hold("lowerarm_l", world.extras.thing("bandage"))
			else:
				_bundle = "open"
			return true
		"cigar_shop":
			if not has("met_old_man"):
				return false
			var s = world._someone("keeper", "shopkeeper", "shopkeeper", {"stare": true, "knows": 2})
			s.who.hold("lowerarm_l", world.extras.thing("bandage"))
			return true
		"house":
			var y: float = world.area.low
			if has("list_got"):                                  # he has put a lamp on the floor by the stairs
				var l: Node3D = world.extras.thing("lamp")
				l.position = Vector3(8.72, y + 0.31, 1.86)
				world.extras.put(l)
				_light(Vector3(8.64, y + 0.62, 2.10), Color(1.0, 0.68, 0.36), 2.0, 5.5)
			if has("list_got") and world.engine.with_her != "witness":
				world._someone("stairs_sit", "witness", "witness", {"sit": true, "knows": 2})
				return true
			if world.engine.with_her == "witness":
				world._someone("witness", "witness", "witness", {"stare": true, "knows": 2})
				return true
		"street":
			if not has("list_got"):
				return false
			_rail_light = _light(Vector3(34.30, 1.45, 5.30), Color(1.0, 0.78, 0.54), 2.2, 1.9)      # the street lamp on the bent rail
			_rail_light.light_cull_mask &= ~world.Rig.L_HER             # (she stands half a metre from it: her scarf and hair would glare)
			if world.level > 0:                                  # late: only a few who hurry home
				world._someone("gent", "gent", "", {})
				world._someone("widow", "widow", "", {})
			return true
		"greenhouse":
			var h = world._someone("hunter", "hunter", "wounded", {"knows": 2})
			_lay(h)
			_light(Vector3(4.10, 0.95, 10.95), Color(0.72, 0.82, 1.0), 0.9, 2.4)      # the moon off the stones, on her face when she kneels
			return true
	return false

## The wounded man: on his back, his shoulders against the planter, breathing with his whole chest.
func _lay(h) -> void:
	h.seated = true                                          # (nobody turns him round or stands him up)
	h.who.play("LayToIdle", 0.0)
	h.who.ap.seek(0.0, true)
	h.who.ap.speed_scale = 0.0
	h.who.frozen = true
	h.who.propped = 1.0
	h.who.reach("hand_r", Vector3(0.02, 0.32, -0.30), 0.1)
	_dead(h, chosen(), true)

func _dead(h, on: bool, now: bool = false) -> void:
	h.who.gasp = 0.0 if on else 1.0
	h.who.nod_to = Vector3(0.62, 0.10, 0.30) if on else Vector3(0.10, 0.62, 0.0)
	if on:
		h.who.reach("hand_r", null, 0.8)
	if now:
		h.who.nod = h.who.nod_to

## Which of the single pieces are there now: name -> bool.
func shown() -> Dictionary:
	return {"vine_door": not _door_open, "ph_shut": not _door_open, "ph_open": _door_open,
		"bundle": _bundle == "shut", "bundle_open": _bundle == "open", "ph_drip": _drop, "ph_cover": _in_bed, "ph_made": not _in_bed}

## Shows or hides a piece, and lets her through where it is not.
func set_thing(n: String, on: bool) -> void:
	if not world.area.things.has(n):
		return
	var t: Node3D = world.area.things[n]
	t.visible = on
	for c in t.find_children("*", "CollisionShape3D", true, false):
		c.set_deferred("disabled", not on)

func things() -> void:
	var s := shown()
	for n in s:
		set_thing(n, s[n])
	if world.player != null:
		world.player.who.cover(_in_bed)
	if is_instance_valid(_watch):
		_watch.visible = _bundle == "open"

func who(id: String):
	return world.speaker(id)

# ---------------------------------------------------------------- arriving somewhere

## After the fade in, and on Resume. True: turned2_world.gd has nothing to add.
func ready() -> bool:
	things()
	var e = world.engine
	match world.area.id:
		"priest_house":
			if not has("met_old_man"):
				world.start_dialogue("old_man")
			elif has("slept_there") and not has("left_old_man"):
				world.start_dialogue("old_man_dusk")
			return true
		"cigar_shop":
			if has("left_old_man") and not has("list_got"):
				world.start_dialogue("shop_list")
			return has("met_old_man")
		"house":
			if has("list_got") and not "garlic" in e.ingredients and not has("garlic_given"):
				world.start_dialogue("home_garlic")
				return true
			return has("list_got")
		"street":
			_with_him()
			return has("list_got")
		"greenhouse":
			_with_him()
			if has("met_hunter") and not chosen():
				if world.dlg.active:
					_kneel()
				else:
					listen()
			elif not chosen() and not has("gh1"):
				e.set_flag("gh1")
				_say.append("s11_1")
			return true
	return false

const FENCE := 6.0                    # z of the park railings on her street

## He walks a step behind her; through a door he comes in after her.
func _with_him() -> void:
	if world.engine.with_her != "witness":
		return
	if world._follower != null:                              # he comes through the fence with her, not left on the other side
		world._follower.queue_free()
		world._follower = null
	world._walk_home_with_witness()
	if world.area.id == "street":                            # (a step behind her can be the other side of the park fence)
		var her: Vector3 = world.player.position
		for a in [PI * 0.5, -PI * 0.5, PI * 0.75, -PI * 0.75, 0.6, -0.6]:
			var q: Vector3 = her + world.player.ahead().rotated(Vector3.UP, a) * 1.15
			if (q.z > FENCE) == (her.z > FENCE) and absf(q.z - FENCE) > 0.35 and world.area.bounds.has_point(q + Vector3(0, 0.6, 0)) and world.area.is_free(q):
				q.y = world.area.ground(q)
				world._follower.put(q, world.player.yaw)
				world._fol_begin_tail()
				world._fol_state = "companion"
				break
	var by_door: Array = world.area.spots.get("in_behind", [])
	if not by_door.is_empty() and by_door[0].distance_to(world.player.position) < 2.5:
		world._follower.put(by_door[0], by_door[1])
		world._fol_begin_tail()
		world._fol_state = "companion"

func trigger(id: String) -> void:
	match id:
		"bench", "drops":
			if has("rail_found") and not has("park_" + id):
				world.engine.set_flag("park_" + id)
				_say.append("s10_7" if id == "bench" else "s10_8")
		"gh2", "gh3", "gh4":
			if chosen() or has("met_hunter"):
				return
			for q in [["gh2", "s11_2"], ["gh3", "s11_3"]]:       # in their order, however fast she walks
				if id >= q[0] and not has(q[0]):
					world.engine.set_flag(q[0])
					_say.append(q[1])
			if id == "gh4" and _say.is_empty() and not world.hud.caption_busy():
				world.start_dialogue("hunter_meet")

## A thought of the queue is being said (turned2_act3.gd: what it changes).
func _said(_id: String) -> void:
	pass

## How strong the thirst is on the screen (0..1), -1 = it has nothing to say just now.
func want() -> float:
	return 0.25 + 0.75 * gaze.desire if world.mode == "gaze" else -1.0

func tick(delta: float) -> void:
	if world.mode == "play" and not _say.is_empty() and not world.hud.caption_busy() and world.hud._place_t > 5.0:      # (after the name of the place)
		var id: String = _say.pop_front()
		world.hud.say(Text.DIALOGUE[id])
		_said(id)
	if _dark != _dark_to:
		_dark = move_toward(_dark, _dark_to, delta * _dark_rate)
		world.hud.fade = _dark
		world.hud.fade_color = RED.lerp(Color.BLACK, smoothstep(0.55, 1.0, _dark)) if _dark_to > 0.0 else Color.BLACK

# ---------------------------------------------------------------- what A does

func hidden(iid: String) -> bool:
	match iid:
		"ph_door":
			return not has("met_old_man")
		"park_gate":
			return not world.engine.with_her == "witness" or has("rail_found")
		"park_rail":
			return not has("gate_seen")
		"greenhouse_exit":
			return has("met_hunter") and not chosen()
		"greenhouse_door":
			return not has("rail_found")
	return false

## Nobody talks to a dead man.
## Does the clock run on indoors as well? (turned2_act4.gd: while people come and go by it)
func runs_inside() -> bool:
	return false

## What the place she has come to is called (a key of Text.PLACES).
func title() -> String:
	return world.area.id

func mute(n) -> bool:
	return n.id == "wounded"

func interact(iid: String) -> bool:
	match iid:
		"priest_door":
			if has("met_old_man"):
				TSfx.play(world, "locked", -8.0)
				world.hud.say(Text.INNER["old_door"])
				return true
			world.start_dialogue("house_arrive")
			return true
		"ph_door":
			var o = who("oldman")
			o.talk_to(world.player.position)
			world.hud.say(Text.NPC_LINES["oldman"]["all"], "speech", Text.SPEAKERS["oldman"])
		"bakery_door":
			if not has("list_got"):
				return false
			TSfx.play(world, "locked", -8.0)
			world.hud.say(Text.INNER["locked_end"])
		"park_gate":
			world.start_dialogue("park_gate")
		"park_rail":
			if has("rail_found"):
				_through("in_park")
			else:
				world.start_dialogue("park_rail")
		"park_rail_in":
			_through("out_park")
		"greenhouse_door":
			if has("greenhouse_in"):
				world._go_area("greenhouse", "door", true)
			else:
				world.start_dialogue("greenhouse_door")
		"greenhouse_exit":
			world._go_area("street", "from_greenhouse", true)
		_:
			return false
	return true

## Between the two bent bars, in sight, without a fade (owner 2026-12-27: loading only at front doors). She ducks and steps
## over the plinth; when the man is with her he comes after her.
var _sq: Array = []                   # [who, the points still to come, seconds to wait]

func _through(spawn: String) -> void:
	var to: Vector3 = world.area.spawns[spawn][0]
	var side := signf(to.z - FENCE)
	TSfx.play(world, "cloth", -8.0)
	world.halt()
	world._cand = {}
	world.hud.a_label = ""
	world.mode = "squeeze"
	if is_instance_valid(_rail_light):
		_rail_light.visible = false          # (not in his face either)
	var gap := [Vector3(to.x, 0, FENCE - side * 0.55), Vector3(to.x, 0, FENCE + side * 0.55)]
	_sq = [[world.player, gap + [Vector3(to.x, 0, to.z)], 0.0]]
	if world.engine.with_her == "witness" and world._follower != null:
		_sq.append([world._follower, gap + [Vector3(to.x + 0.95, 0, FENCE + side * 0.95)], 1.5])

func ducking(w) -> bool:
	return not _sq.is_empty() and absf(w.position.z - FENCE) < 0.55 and w.speed > 0.0

func tick_squeeze(dt: float) -> void:
	var busy := false
	for q in _sq:
		var w = q[0]
		if q[2] > 0.0 or q[1].is_empty():
			busy = busy or q[2] > 0.0
			q[2] -= dt
			w.stop()
			continue
		busy = true
		var d := Vector3(q[1][0].x - w.position.x, 0, q[1][0].z - w.position.z)
		var off := absf(w.position.z - FENCE)
		var v := lerpf(0.8, 1.5, smoothstep(0.25, 0.8, off)) if d.length() < 2.0 else 3.0
		var s := minf(v * dt, d.length())
		if d.length() > 0.05:
			w.face_dir(d.normalized(), dt, 9.0)
		w.position += d.normalized() * s
		w.position.y = world.area.ground(w.position) + 0.15 * exp(-pow(off / 0.22, 2.0))
		w.speed = v
		w.who.walk_at(v)
		if w != world.player:
			w.who.sneaking = ducking(w)
		if d.length() - s < 0.03:
			q[1].pop_front()
	if busy:
		return
	_sq = []
	if is_instance_valid(_rail_light):
		_rail_light.visible = true
	var e = world.engine
	e.pos = Vector2(world.player.position.x, world.player.position.z)
	e.yaw = world.player.yaw
	world.mode = "play"
	if e.with_her == "witness":
		if world._follower == null:
			_with_him()
		else:
			world._fol_begin_tail()
			world._fol_state = "companion"
	world.save_game()

## Somebody she talks to in free play. True: said.
func talk(n) -> bool:
	match n.id:
		"oldman":
			world.start_dialogue("old_man_talk")
			return true
		"shopkeeper":
			if has("list_got"):
				return _line(n, "shopkeeper_later", "shopkeeper")
		"witness":
			if world.engine.with_her == "witness":
				return _line(n, "witness_later", "witness")
	return false

func _line(n, key: String, name: String) -> bool:
	n.talk_to(world.player.position)
	world.hud.say(Text.NPC_LINES[key]["all"], "speech", Text.SPEAKERS[name])
	return true

## She and the man from the bar are on their way to the cigar shop.
func to_shop_with_him() -> bool:
	return has("matches_shown") and not has("shop_scene")

## Are the two long ways open (turned2_tunnels.gd LINKS)? While the story leads her, only where it leads.
func link_open(n: String) -> bool:
	if n == "quay":
		return to_shop_with_him() or mission() == "home_list"
	return has("watch_shown") and not has("walk1") or has("left_old_man") and not has("list_got")

## The light for such a way: at its gate, and once she is through that, in the middle.
func gate(n: String) -> Array:
	for l in Tunnels.links(world.area.id):
		if l[0].name == n and Tunnels.link_in(l[0], world.area.id, world.player.position):
			return ["at:%s_mid" % n]
	return [n + "_gate"]

## Where the golden light hangs for the missions of this part (ids of turned2_area.gd interacts, or "npc:<id>").
func ways() -> Array:
	var at: String = world.area.id
	var in_park: bool = at == "street" and world.player.position.z > 6.1 and has("rail_found")
	match mission():
		"old_man":
			return ["npc:oldman"] if at == "priest_house" else []
		"to_shop":
			return {"harbor": ["cigar_door"], "night_road": gate("woods")}.get(at, [])
		"home_list":
			return {"cigar_shop": ["cigar_exit"], "harbor": gate("quay"), "street": ["house_door"]}.get(at, [])
		"greenhouse":
			if at == "street":
				return ["park_rail"] if has("gate_seen") else ["park_gate"]
			return world.way_out()
		"blood":
			if at == "street":
				return ["greenhouse_door"] if in_park else ["park_rail"]
			return world.way_out()
		"home_fed":
			if at == "street":
				return ["park_rail_in"] if in_park else ["house_door"]
			return ["greenhouse_exit"] if at == "greenhouse" else []
	return []

## The place she will need next (it is built while she looks round).
func next_place() -> String:
	return {"night_road": "harbor" if has("left_old_man") else "priest_house", "priest_house": "night_road" if has("slept_there") else ""}.get(world.area.id,
		"greenhouse" if world.area.id == "street" and mission() in ["greenhouse", "blood"] else "")

# ---------------------------------------------------------------- scenes

## The scene is about to start (or is taken up again).
func before_scene(id: String) -> void:
	picture = ""
	if id == "old_man_talk":
		var o = who("oldman")
		var q: Array = world.area.spots["chair_sit"]
		o.put(q[0], q[1])
		o.seated = true
		o.who.play("Sitting_Idle_Loop", 0.0)
		world._pose_at = "armchair"
		world.player.collision_mask = 0
		world._sit_up()
		world.player.who.look(o.who.head())
	elif id == "home_garlic" or id == "home_garlic_eat" and who("witness") != null:
		var g: Array = world.area.spots["garlic"]
		world.player.put(g[0], g[1])

## Resume in the middle of a scene: everything that has happened in it up to this line, at once.
func replay() -> void:
	var dlg = world.dlg
	before_scene(dlg.scene_id)
	var nodes: Dictionary = dlg.scenes.get(dlg.scene_id, {}).get("nodes", {})
	var from := {str(dlg.scenes.get(dlg.scene_id, {}).get("start", "")): ""}
	var todo: Array = from.keys()
	while not todo.is_empty() and not from.has(dlg.node_id):
		var n: String = todo.pop_front()
		var q: Dictionary = nodes.get(n, {})
		var next: Array = [q.get("next", ""), q.get("then", ""), q.get("else", "")]
		for o in q.get("options", []):
			next.append(o.get("next", ""))
		for m in next:
			if str(m) != "" and not from.has(str(m)):
				from[str(m)] = n
				todo.append(str(m))
	var way: Array = []
	var at: String = dlg.node_id
	while at != "" and from.has(at):
		way.push_front(at)
		at = from[at]
	for n in way:
		for f in nodes.get(n, {}).get("effects", []):
			if str(f).begins_with("stage:"):
				stage(str(f).substr(6), true)

## A `stage:` event. now: a Resume, so nothing moves, it simply is so.
func stage(n: String, now: bool = false) -> void:
	var p = world.player
	if n.begins_with("wear_"):
		_wear(n.substr(5), now)
		return
	match n:
		"door_open":
			_door_open = true
			set_thing("vine_door", false)
			if who("oldman") == null:
				world._someone("vine_doorway", "oldman", "oldman", {"stare": true, "knows": 2})
				var at: Vector3 = world.area.spots["vine_doorway"][0]
				_light(at + Vector3(0.36, 1.75, -0.55), Color(1.0, 0.68, 0.36), 1.9, 5.5)
			if not now:
				TSfx.play(world, "creak", -6.0, 0.8)
		"collar":
			p.who.take_off("scarf")
			p.who.reach("hand_l", Vector3(0.072, 1.420, 0.098), 0.7, Vector3(-0.22, 0.06, -1.0), Vector3(-0.88, 0.36, -0.10))      # her hair drawn aside from the bite, as at the mirror
			if not now:
				TSfx.play(world, "cloth", -6.0)
		"collar_back":
			world._make_her()
			p.who.reach("hand_l", null, 0.5)
		"bundle_open":
			_bundle = "open"
			things()
			if not now:
				TSfx.play(world, "cloth", -4.0)
		"arm_wet":
			_arm(true)
		"look_stove":
			_turn_to(p, world.area.spots["stove"][0])
		"drip":
			_drop = true
			things()
			_turn_to(p, world.area.spots["drip"][0])
		"leave":
			_leave(now)
		"to_bed":
			world._stand_up("")
			world._lie_down("phbed")
			_in_bed = true
			things()
			var o = who("oldman")
			if o != null:
				o.seated = false
				o.put(world.area.spots["oldman_desk"][0], world.area.spots["oldman_desk"][1])
				o.who.idle_clip = "Idle_Loop"
				o.who.play("Idle_Loop", 0.0)
		"door":
			_door_open = true
			things()
			var o = who("oldman")
			o.put(world.area.spots["oldman_door"][0], world.area.spots["oldman_door"][1])
			o.who.reach("hand_r", null, 0.1)
			p.put(world.area.spots["leaving"][0], world.area.spots["leaving"][1])
			if not now:
				TSfx.play(world, "door", -4.0, 0.9)
		"he_stands":
			var w = who("witness")
			w.seated = false
			w.put(world.area.spots["stairs_stand"][0], world.area.spots["stairs_stand"][1])
			w.who.idle_clip = "Idle_Loop"
			w.who.play("Idle_Loop", 0.0 if now else 0.35)
		"kneel":
			_kneel()
		"gaze":
			_to_gaze = true
		"press":
			_kneel()
			var h = who("wounded")
			p.who.hold("hand_r", world.extras.thing("leaf"))
			p.who.reach("hand_r", p.global_transform.affine_inverse() * (blood_at() + Vector3(0, 0.05, 0)), 0.9)
			h.who.reach("hand_r", null, 0.6)
		"chew":
			p.who.hold("hand_r", world.extras.thing("leaf"))
			p.who.touch_self("mouth", 0.8)
			world._after(2.6, _hands_down)
		"dies":
			_hands_down()
			_dead(who("wounded"), true, now or _dark > 0.5)
		"he_comes":
			var w = who("witness")
			if w != null:
				w.put(world.area.spots["come"][0], world.area.spots["come"][1])
		"get_up":
			world._stand_up("")
			p.put(world.area.spots["after"][0], world.area.spots["after"][1])
		"red":
			_dark_to = 1.0
			_dark_rate = 0.55
			if now:
				_dark = 0.999
			else:
				TSfx.play(world, "pulse", -2.0)
		"back":
			_dark_to = 0.0
			_dark_rate = 0.34
			_dark = 0.001 if now else _dark
			world._stand_up("")
			p.put(world.area.spots["turned"][0], world.area.spots["turned"][1])
			var w = who("witness")
			if w != null:
				w.put(world.area.spots["wait"][0], world.area.spots["wait"][1])
				w.stand("Idle_Loop")
				w.afraid = true

func _hands_down() -> void:
	world.player.who.reach("hand_r", null, 0.6)
	world.player.who.drop("hand_r")

func _turn_to(w, at: Vector3) -> void:
	w.face(at)
	w.who.look(at)

## The cloth on the shopkeeper's arm: dry or wet.
func _arm(wet: bool) -> void:
	var s = who("shopkeeper")
	if s != null:
		s.who.hold("lowerarm_l", world.extras.thing("bandage_wet" if wet else "bandage"))

## Another dress out of the wardrobe (or the stranger's coat left at home, or taken again).
func _wear(what: String, now: bool) -> void:
	var e = world.engine
	match what:
		"coat", "no_coat":
			e.coat_off = what == "no_coat"
		_:
			e.outfit = "" if what == "first" else what
	if not now:
		TSfx.play(world, "cloth", -3.0)
		world.hud.fade = 1.0                               # (behind a blink)
		world.create_tween().tween_property(world.hud, "fade", 0.0, 0.55)
	world._make_her()

## The shopkeeper goes to the door, turns round on the threshold, and the door closes between them (owner 2027-01-02: 'the
## shopkeeper leaves the house, walking backwards... it seems a little awkward').
func _leave(now: bool) -> void:
	var s = who("shopkeeper")
	if s == null:
		return
	world._npcs.erase(s)
	world.player.put(world.area.spots["aside"][0], world.area.spots["aside"][1])
	if now:
		s.queue_free()
		return
	s.put(world.area.spots["he_goes"][0], world.area.spots["he_goes"][1])
	_door_open = true
	things()
	TSfx.play(world, "door", -4.0)
	var out: Vector3 = world.area.spots["doorway"][0]
	var tw: Tween = s.create_tween()
	s.collision_layer = 0
	s.who.look(Vector3.INF)
	s.who.idle_clip = "Idle_Loop"
	var turn := func(to: Vector3, seconds: float) -> void:
		var was: float = s.yaw
		var by := angle_difference(was, atan2(to.x - s.position.x, to.z - s.position.z))
		s.create_tween().tween_method(func(k: float):
			s.yaw = was + by * k
			s.rotation.y = s.yaw, 0.0, 1.0, seconds)
	var away := out + Vector3(0.0, 0.0, 2.6)
	var far: float = Vector2(out.x - s.position.x, out.z - s.position.z).length()
	tw.tween_callback(turn.bind(out, 0.35))
	tw.tween_callback(s.who.walk_at.bind(1.15))
	tw.tween_property(s, "position", out, maxf(0.4, far / 1.15))
	tw.tween_callback(s.who.walk_at.bind(0.0))
	tw.tween_callback(func():                                # on the threshold: one look back at her
		turn.call(world.player.position, 0.5)
		s.who.look(world.player.who.head()))
	tw.tween_interval(1.5)
	tw.tween_callback(func():
		s.who.look(Vector3.INF)
		turn.call(away, 0.45))
	tw.tween_interval(0.25)
	tw.tween_callback(s.who.walk_at.bind(1.15))
	tw.tween_property(s, "position", away, 2.2)
	tw.tween_callback(_shut_door)
	tw.tween_callback(s.queue_free)

func _shut_door() -> void:
	_door_open = false
	things()
	TSfx.play(world, "door_close", -4.0)

var _rail_light: OmniLight3D

func _light(at: Vector3, c: Color, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = at
	o.light_color = c
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.2
	o.shadow_enabled = world.level >= 2
	world.extras.put(o)
	return o

## On her knees beside him.
func _kneel() -> void:
	var p = world.player
	if world._pose == "kneel":
		return
	var q: Array = world.area.spots["kneel"]
	p.put(q[0], q[1])
	world._pose = "kneel"
	p.who.idle_clip = "Fixing_Kneeling"
	p.who.play("Fixing_Kneeling", 0.0)
	p.who.ap.seek(0.6, true)
	p.who.ap.speed_scale = 0.0
	p.who.frozen = true

## The scene is over; free play again unless this says otherwise. True: she stays in the pose she is in.
func keeps_pose() -> bool:
	return _to_gaze

func after_scene(id: String) -> void:
	picture = ""
	if _to_gaze:
		_to_gaze = false
		listen()
	elif id == "old_man":
		world._make_her()                                  # (the scarf is back)
	elif id == "home_garlic":
		world.hud.say(world.hud.items_words(), "hint", "", 9.0)

func listen() -> void:
	_kneel()
	gaze.begin()
	world.save_game()

# ---------------------------------------------------------------- him

func mouth_at() -> Vector3:
	return who("wounded").who.head()

func blood_at() -> Vector3:
	return who("wounded").who.on_body("spine_02", Vector3(0.04, 1.16, 0.12))

# ---------------------------------------------------------------- pictures

const SHOTS := {
	"house_arrive:d1": "vine_door", "house_arrive:d2": "vine_man", "house_arrive:d6": "vine_door",
	"old_man:m1": "lamp", "old_man:w2": "bundle", "old_man:w3": "bundle_near", "old_man:b1": "arm", "old_man:b2": "arm_near",
	"old_man:b4a": "stove", "old_man:b4b": "drip", "old_man:b7": "he_goes", "old_man_dusk:d4": "door_out",
	"shop_list:n1": "shop", "shop_list:n15": "counter", "shop_list:n19": "keeper",
	"home_garlic:n4": "parcel", "home_garlic:n5": "parcel",
	"park_gate:n1": "gate", "park_rail:n4": "rail", "greenhouse_door:n1": "glasshouse", "greenhouse_door:n4": "glasshouse",
	"hunter_meet:n1": "him_wide", "hunter_fight:n1": "cut", "hunter_fight:n9": "him_near", "hunter_fight:n12": "him_wide",
	"hunter_feed:n1": "cut", "hunter_feed:n6": "friend_far", "hunter_feed:n7": "friend_far", "hunter_feed:n9": "friend", "hunter_feed:n11": "both",
}

## A picture of its own for this line. True: the camera has it.
func shot(scene: String, node: String, spk: String) -> bool:
	var n: String = SHOTS.get(scene + ":" + node, "")
	if n == "" and world.area.id == "greenhouse":
		n = {"wounded": "him", "hunter": "him", "witness": "friend"}.get(spk, "her")
	if n == "" or n == picture:
		picture = n
		return n != ""
	var q := _picture(n)
	picture = n if not q.is_empty() else ""
	if q.is_empty():
		return false
	world.rig._cut(q[0], q[1], q[2], q[3] if q.size() > 3 else 0.10)
	world.rig._shot["fixed"] = true
	if n in ["rail", "drip"]:                              # through her own eyes
		world.rig._shot["hide"] = true
	return true

const NEEDS := {"vine_man": "oldman", "lamp": "oldman", "arm": "shopkeeper", "arm_near": "shopkeeper", "shop": "shopkeeper", "keeper": "shopkeeper",
	"parcel": "witness", "friend": "witness", "friend_far": "witness"}

## [from, to, field of view, slow push in]; empty: the camera chooses.
func _picture(n: String) -> Array:
	if NEEDS.has(n) and who(NEEDS[n]) == null:
		return []
	var up := Vector3.UP
	var a = world.area
	# (standing: from where she stands, for she may have got up only this moment)
	var her: Vector3 = world.player.who.head() if world._pose != "stand" else world.player.position + up * 1.56
	match n:
		"vine_door":
			var d: Vector3 = a.spots["vine_doorway"][0]
			return [d + Vector3(-1.55, 1.75, 4.1), d + Vector3(0.05, 1.25, 0), 44.0]
		"vine_man":
			var h: Vector3 = who("oldman").who.head()
			return [h + Vector3(-0.34, 0.02, 1.25), h - up * 0.10, 34.0]
		"lamp":
			var h: Vector3 = who("oldman").who.head()
			return [her + (h - her) * Vector3(0.62, 0, 0.62) + Vector3(-0.42, 0.10, 0.05), her - up * 0.04, 40.0]
		"bundle":
			return [Vector3(2.98, 1.36, 3.02), Vector3(2.50, 0.80, 2.38), 40.0]
		"bundle_near":
			return [Vector3(2.62, 1.06, 2.66), Vector3(2.52, 0.785, 2.42), 27.0]
		"arm":
			var w: Vector3 = who("shopkeeper").who.bone("lowerarm_l").lerp(who("shopkeeper").who.bone("hand_l"), 0.5)
			var f: Vector3 = who("shopkeeper").ahead()
			return [w + f * 0.85 + f.cross(up) * -0.35 + up * 0.28, w + up * 0.05, 36.0]
		"arm_near":
			var w: Vector3 = who("shopkeeper").who.bone("lowerarm_l").lerp(who("shopkeeper").who.bone("hand_l"), 0.5)
			var f: Vector3 = who("shopkeeper").ahead()
			return [w + f * 0.46 + f.cross(up) * -0.20 + up * 0.14, w, 28.0, 0.35]
		"stove":
			return [Vector3(4.10, 0.98, 2.35), Vector3(4.02, 0.44, 0.88), 36.0, 0.30]
		"drip":
			return [Vector3(2.98, 0.72, 3.98), a.spots["drip"][0], 30.0, 0.25]
		"he_goes":
			return [Vector3(3.02, 1.56, 1.72), Vector3(3.16, 1.16, 4.9), 48.0]
		"door_out":
			return [Vector3(3.95, 1.62, 1.95), Vector3(3.15, 1.18, 5.0), 50.0]
		"shop":
			var h: Vector3 = who("shopkeeper").who.head()
			return [her + Vector3(0.55, 0.10, 0.75), h - up * 0.18, 42.0]
		"counter":
			return [Vector3(3.62, 1.50, 2.75), Vector3(3.18, 1.08, 1.72), 40.0]
		"keeper":
			var h: Vector3 = who("shopkeeper").who.head()
			return [h + Vector3(0.30, 0.0, 1.20), h - up * 0.05, 34.0, 0.18]
		"parcel":
			var w = who("witness")
			var m: Vector3 = w.global_transform * world.extras.point(w, "show")
			return [m + w.ahead() * 0.95 + up * 0.36 + w.ahead().cross(up) * -0.42, m + up * 0.14, 38.0]
		"gate":
			return [Vector3(39.6, 1.72, 3.2), Vector3(41.3, 1.25, 5.9), 44.0]
		"rail":
			return [Vector3(34.60, 1.18, 5.18), Vector3(34.79, 0.80, 6.15), 34.0, 0.10]
		"glasshouse":
			return [Vector3(39.2, 1.80, 15.6), Vector3(41.6, 1.75, 22.0), 56.0]
		"him":
			var h := mouth_at()
			return [h + Vector3(-0.10, 0.42, -0.98), h - up * 0.05, 36.0]
		"him_near":
			var h := mouth_at()
			return [h + Vector3(0.16, 0.34, -0.66), h - up * 0.02, 32.0, 0.12]
		"him_wide":
			var h := mouth_at()
			return [h + Vector3(2.05, 0.95, 1.75), h + Vector3(0.42, 0.02, -0.42), 44.0]        # from behind him: both faces
		"her":
			if world._pose == "kneel":
				return [mouth_at() + Vector3(0.16, 0.14, -0.10), her - up * 0.05, 44.0]           # as he sees her
			return [her + world.player.ahead() * 1.05 + world.player.ahead().cross(up) * 0.5, her - up * 0.05, 40.0]
		"cut":
			var c := blood_at()
			return [c + Vector3(0.32, 0.52, -0.52), c, 34.0, 0.15]
		"friend":
			var h: Vector3 = who("witness").who.head()
			var f: Vector3 = who("witness").ahead()
			if world._pose == "kneel":                       # from below, as she sees him: he looks down
				return [h + f * 0.95 + f.cross(up) * 0.22 - up * 0.52, h - up * 0.04, 38.0]
			return [h + f * 1.15 + f.cross(up) * 0.32, h - up * 0.06, 36.0]
		"friend_far":
			var h: Vector3 = who("witness").who.head()
			return [her + (her - h).normalized() * 0.65 + (h - her).cross(up).normalized() * 0.42 + up * 0.10, h - up * 0.20, 34.0]
		"both":
			return [Vector3(4.7, 1.45, 12.7), Vector3(3.7, 1.15, 9.2), 48.0]
	return []

## The last picture: away from the two of them, down the length of the greenhouse. False: not this part's ending.
func ending() -> bool:
	if world.area.id != "greenhouse":
		return false
	world.rig._cut(Vector3(4.15, 1.55, 8.4), Vector3(3.55, 0.95, 11.4), 44.0, -1.55)
	return true

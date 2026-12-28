extends "res://scripts/games/turned2/turned2_act2.gd"

## Turned (3D), phase 2 of the big game (docs/turned2/PHASE2_SCRIPT.md): the two roads that part in the greenhouse.
##   FIGHT    the apothecary at midnight, the church's family tree, the name that fills in, the man with the silver watch
##   EMBRACE  the walk home, noon in the sun, the three visitors, the lesson in the square
## It stands on turned2_act2.gd (phase 1) and does only what phase 2 adds; whatever it does not know it hands down.
## A scene starts by itself when its moment has come (_due()), so a saved game finds its way back into the story.
## The feeding itself is turned2_feed.gd; the microscope and the name are drawn by turned2_inset.gd.

const Feed = preload("res://scripts/games/turned2/turned2_feed.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")

const MORE := ["apothecary", "church"]                # planned by turned2_act3_rooms.gd
const TREE := "res://games/turned2/tex/family_tree.webp"
const TREE_AT := Vector3(27.085, 1.93, 4.0)           # turned2_act3_rooms.gd
const TREE_SIZE := Vector2(1.60, 2.80)
const HIS := Vector2(0.258, 0.900)                    # the two names on it, and where their branches meet (tools/turned2_tree.py)
const HERS := Vector2(0.877, 0.910)
const MEET := Vector2(0.566, 0.215)
const TOP := Vector2(0.50, 0.115)

var feed
var inset = null                     # turned2_inset.gd (null in the headless tests)
var _front := false                  # her own front door stands open
var _turned := false                 # he hangs with his face to the wall
var _second: OmniLight3D = null      # the healer's other lamp
var _tree: ShaderMaterial = null
var _trace := 0.0
var _trace_to := 0.0
var _lying: Node3D = null            # the list on the counter
var _noon_t := 0.0
var _beam: SpotLight3D = null        # noon in her bedroom: the stripe on her hand, and the window beside her
var _sunny: OmniLight3D = null
var _telling := false                # what the sun does to her now is being said
var _heard := 0.0                    # how long the lamplighter goes on looking round
var _late := 0.0                     # seconds of free play since she came to this place

func _init(p_world) -> void:
	super(p_world)
	feed = Feed.new(p_world)

func fight() -> bool:
	return world.engine.path == "fight"

func embrace() -> bool:
	return world.engine.path == "embrace"

func fed() -> bool:
	return has("first_lives") or has("first_dies")

func clear() -> void:
	super()
	feed.stop()
	_front = false
	_second = null
	_tree = null
	_trace = 0.0
	_trace_to = 0.0
	_lying = null
	_beam = null
	_sunny = null
	_noon_t = 0.0
	_telling = false
	_heard = 0.0
	_sent = []
	_late = 0.0
	if inset != null:
		inset.clear()

# ---------------------------------------------------------------- people and things

func people() -> bool:
	var e = world.engine
	match world.area.id:
		"apothecary":
			_second = _light(world.area.spots["second_lamp"][0], Color(1.0, 0.70, 0.38), 1.9, 6.0)
			world._someone("healer", "healer", "healer", {"stare": true, "knows": 2})
			if e.with_her == "witness":
				world._someone("witness", "witness", "witness", {"stare": true, "knows": 2})
			if has("healed"):
				_lamp_out(true)
			return true
		"church":
			_hang_tree()
			world._someone("clerk_door" if has("tree_read") else "clerk", "clerk", "clerk", {"stare": true})
			return true
		"house":
			_turned = has("letters_it")
			if embrace() and mission() == "noon":              # he has slept in the chair by her door, if he has slept
				_floor_lamp()
				var waking: bool = not has("noon_woke") or world.dlg.active and world.dlg.scene_id == "noon"
				world._someone("noon_he" if waking else "noon_landing", "witness", "witness", {"stare": true, "knows": 2})
				return true
			if embrace() and (mission() == "knock" or has("part2_over")) and not world.dlg.active:
				super()
				_off_the_stairs()
				return true
		"street":
			if embrace():
				return _street_after()
	return super()

## Her street on the other road: by night after the greenhouse, at noon, and at midnight in the square.
func _street_after() -> bool:
	match mission():
		"noon", "shade_home":                                      # Sunday, noon: nobody looks at her neck
			world._someone("vendor", "vendor", "vendor", {})
			world._someone("coachman", "coachman", "coachman", {})
			world._someone("parasol_noon", "parasol", "", {"stare": true, "knows": 2})
			world._someone("maid", "maid", "", {})
			if world.level > 0:
				world._someone("gent", "gent", "", {})
				world._someone("widow", "widow", "", {})
				world._someone("newspaper", "newspaper", "", {})
		"bench":
			world._someone("teacher", "thin", "thin", {"stare": true, "knows": 2})
			var s = world._someone("sleeper", "nightwatch", "sleeper", {"sit": true})
			s.who.propped = 0.34                                   # his chin on his chest, breathing slowly
			s.who.gasp = 0.5
			s.who.gasp_rate = 1.25
			s.who.nod = Vector3(0.62, 0.16, -0.42)
			s.who.nod_to = s.who.nod
			world._someone("lamps", "lamplighter", "lamplighter", {})
			_light(world.area.spots["sleeper"][0] + Vector3(-0.5, 2.3, 0.6), Color(1.0, 0.78, 0.50), 0.7, 3.4)
		_:
			_rail_light = _light(Vector3(34.30, 1.45, 5.30), Color(1.0, 0.78, 0.54), 2.2, 1.9)
			_rail_light.light_cull_mask &= ~world.Rig.L_HER
			if not has("parasol_met"):
				world._someone("parasol_night", "parasol", "parasol", {"stare": true, "knows": 2})
	return true

func _floor_lamp() -> void:
	var y: float = world.area.low
	var l: Node3D = world.extras.thing("lamp")
	l.position = Vector3(8.72, y + 0.31, 1.86)
	world.extras.put(l)
	_light(Vector3(8.64, y + 0.62, 2.10), Color(1.0, 0.68, 0.36), 2.0, 5.5)

func shown() -> Dictionary:
	var s := super()
	s.merge({"front_shut": not _front, "front_open": _front, "portrait_front": not _turned, "portrait_back": _turned})
	return s

## The painted tree under its glass: a surface of its own, because two branches of it light up.
func _hang_tree() -> void:
	_tree = world.mats.make(Mats.PICTURE)
	if ResourceLoader.exists(TREE):
		_tree.set_shader_parameter("tex", load(TREE))
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = TREE_SIZE
	mi.mesh = q
	mi.material_override = _tree
	mi.position = TREE_AT + Vector3(-0.022, 0, 0)
	mi.rotation.y = -PI * 0.5
	mi.layers = Mats.Air.LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.extras.put(mi)
	_trace = 1.0 if has("tree_read") else 0.0
	_trace_to = _trace
	_tree.set_shader_parameter("trace", _trace)

## A point of the painting (0..1 from its left, 0..1 from its top) in the room.
func on_tree(q: Vector2) -> Vector3:
	return TREE_AT + Vector3(-0.03, (0.5 - q.y) * TREE_SIZE.y, (q.x - 0.5) * TREE_SIZE.x)

func _lamp_out(now: bool) -> void:
	set_thing("second_lamp", false)
	if _second == null:
		return
	if now:
		_second.visible = false
	else:
		var tw := _second.create_tween()
		tw.tween_property(_second, "light_energy", 0.0, 0.5)
		TSfx.play(world, "breath", -8.0, 1.3)

# ---------------------------------------------------------------- arriving somewhere

## While the screen is still black: she wakes up lying down.
func arrive() -> void:
	if world.area.id == "house" and mission() == "noon" and not has("noon_woke"):
		world._lie_down("bed")

func ready() -> bool:
	things()
	var e = world.engine
	match world.area.id:
		"apothecary":
			return true
		"church":
			_with_him()
			return true
		"street":
			if chosen():
				_with_him()
				if embrace() and mission() == "noon" and not e.show_bars:
					e.show_bars = true
				if embrace() and mission() in ["noon", "shade_home"]:
					world.hud.reveal("bars")
				if mission() == "bench" and e.unlock_button("b"):         # she never went into the alley: now she needs it
					e.set_flag("alley")
					world.hud.reveal("b")
				return true
		"house":
			if chosen():
				if mission() == "knock" and not has("visited"):
					TSfx.play(world, "knock", -5.0)
					_say.append("s15B_1")
				return true
	return super()

## The scene whose moment has come, "" = none.
func _due() -> String:
	var at: Vector3 = world.player.position
	match world.area.id:
		"apothecary":
			if not has("healed"):
				return "healer"
		"church":
			if not has("clerk_met"):
				return "clerk"
			if has("tree_read") and not has("clerk_done"):
				return "clerk_again"
		"street":
			if fight() and not has("light_seen") and at.z < FENCE - 0.6 and _late > 1.2:
				return "street_light"
			if embrace() and mission() == "home_fed" and not has("parasol_met") and who("parasol") != null and at.distance_to(who("parasol").position) < 8.0:
				return "parasol_lamp"
			if mission() == "bench" and not has("lesson") and _late > 0.4:
				return "lesson"
		"house":
			if embrace() and mission() == "home_fed" and not has("home_talk"):
				return "home_talk"
			if mission() == "noon" and not has("noon_woke"):
				return "noon"
			if fed() and not has("lesson_home"):
				return "lesson_home"
	if fight() and has("letters_il") and has("letters_it") and not has("lilith") and world.area.id in ["house", "street"] and _late > 0.8:
		return "lilith"
	return ""

func trigger(id: String) -> void:
	if id == "yard":
		if mission() == "name" and not has("yard"):
			world.engine.set_flag("yard")
			_say.append("s15A_1")
		return
	super(id)

func tick(delta: float) -> void:
	super(delta)
	if world.mode == "feed":
		return
	if _tree != null and _trace != _trace_to:
		_trace = move_toward(_trace, _trace_to, delta * 0.24)
		_tree.set_shader_parameter("trace", _trace)
	world.engine.draining = 0.0
	if world.mode != "play":
		return
	_late += delta
	_tick_sent()
	if chosen() and _say.is_empty() and not world.hud.caption_busy() or world.area.id in ["apothecary", "church"]:
		var s := _due()
		if s != "":
			world.start_dialogue(s)
			return
	if has("part2_over") and not has("tbc2_said") and world.area.id == "house" and _late > 1.0:
		world.engine.set_flag("tbc2_said")
		world.engine.set_mission("")
		world.hud.say(Text.INNER["house_tbc"], "inner", "", 5.0)
	if world.area.id == "street" and embrace():
		if mission() in ["noon", "shade_home"]:
			_noon(delta)
		elif mission() == "bench":
			_square(delta)
		elif mission() == "home_fed":
			_home_again()

func _home_again() -> void:
	for q in [["13B1", "s13B_1", 2.0], ["13B2", "s13B_2", 11.0]]:
		if _late > q[2] and not has(q[0]):
			world.engine.set_flag(q[0])
			_say.append(q[1])
			return

## In the sun: at first only people who smile; then the Blood goes down, and with half of it the day is over for her.
func _noon(delta: float) -> void:
	var e = world.engine
	var half: bool = e.blood < e.max_blood * 0.5
	e.draining = 0.0 if e.blood < e.max_blood * T.f("hunger.low_frac") else (T.f("hunger.drain_low_per_s") if half else T.f("hunger.drain_per_s"))
	_noon_t += delta
	for q in [["noon1", "s14B_5", 4.0], ["noon2", "s14B_6", 13.0], ["noon3", "s14B_7", 23.0]]:
		if _noon_t > q[2] and not has(q[0]) and not half:
			e.set_flag(q[0])
			_say.append(q[1])
	if half and mission() == "noon" and not _telling:
		_telling = true
		_say = ["s14B_8", "s14B_9", "s14B_10", "s14B_11"]

## A thought of the queue is being said: what it changes.
func _said(id: String) -> void:
	match id:
		"s14B_8":
			world._throb_t = 0.0
			TSfx.play(world, "burn", -6.0)
		"s14B_9":
			world._add_journal("noon")
			world.engine.set_mission("shade_home")

# ---------------------------------------------------------------- the lesson: the lamplighter and his round

func _square(delta: float) -> void:
	var l = who("lamplighter")
	var p = world.player
	if l == null:
		return
	if has("lesson_wary"):                                       # he has seen her: he stands and looks until she is well away
		l._wait = 0.3
		l.face(p.position, delta, 4.0)
		l.who.look(p.who.head())
		if p.position.distance_to(world.area.spots["sleeper"][0]) > T.f("lesson.away_m"):
			world.engine.clear_flag("lesson_wary")
			l.who.look(Vector3.INF)
		return
	var d: float = p.position.distance_to(l.position)
	if p.speed > 0.4 and not world.engine.sneaking and d < T.f("lesson.hears_m"):
		_heard = 1.8
	if _heard > 0.0:                                             # steps behind him: he looks round
		_heard -= delta
		l._wait = 0.2
		l.face(p.position, delta, 4.5)
		l.who.look(p.who.head())

## Would he see it now?
func watched() -> bool:
	var l = who("lamplighter")
	if l == null:
		return false
	var d: Vector3 = world.player.position - l.position
	d.y = 0.0
	return d.length() < T.f("lesson.sees_m") and l.ahead().angle_to(d) < deg_to_rad(T.f("lesson.sees_deg"))

func _feed() -> void:
	if watched():
		world.start_dialogue("lesson_seen")
		return
	var q: Array = world.area.spots["feed"]
	world.player.put(q[0], q[1])
	world.save_game()
	feed.begin()

## While nobody speaks he does not sit on the stairs: they are one metre wide, and she could not go up.
func _off_the_stairs() -> void:
	var w = who("witness")
	if w == null or not w.seated:
		return
	w.seated = false
	w.who.idle_clip = "Idle_Loop"
	w.who.play("Idle_Loop", 0.0)
	_put(w, "witness")

## How strong the thirst is on the screen (0..1), -1 = it has nothing to say just now.
func want() -> float:
	if world.mode == "feed":
		return 0.30 + 0.70 * feed.k
	return super()

func after_ending() -> void:
	var s = who("silver")
	if s != null:
		world._npcs.erase(s)
		s.queue_free()
	if embrace():
		_off_the_stairs()
	_late = 0.0

# ---------------------------------------------------------------- what A does

func hidden(iid: String) -> bool:
	match iid:
		"apothecary_door":
			return not (fight() and has("light_seen"))
		"church_door":
			return not (fight() and has("healed"))
		"old_stone":
			return not (fight() and has("tree_read"))
		"family_tree":
			return mission() != "tree"
		"park_gate", "park_rail", "greenhouse_door":
			return chosen() or super(iid)                        # nobody goes back there
		"park_rail_in":
			return false
	return super(iid)

func verb_for(iid: String) -> String:
	match iid:
		"portrait":
			return "turn" if mission() == "name" and not has("letters_it") else ""
		"front_door":
			return "lock" if mission() == "lock_door" else ""
		"npc:sleeper":
			return "feed"
	return ""

## The sleeping man is hers only from behind, and only when nobody hears her come.
func mute(n) -> bool:
	if n.id == "sleeper":
		return has("lesson_wary") or not has("lesson") or fed() or not world.engine.sneaking or world.player.position.x > 98.95
	if n.id == "lamplighter" and mission() == "bench" or n.id == "parasol" and embrace():
		return true
	return super(n)

func interact(iid: String) -> bool:
	var e = world.engine
	match iid:
		"apothecary_door":
			TSfx.play(world, "door", -4.0)
			world._go_area("apothecary", "from_street", true)
		"apothecary_exit":
			TSfx.play(world, "door", -4.0)
			world._go_area("street", "from_apothecary", true)
		"church_door":
			if has("clerk_done"):
				TSfx.play(world, "locked", -8.0)
				world.hud.say(Text.INNER["locked_end"])
			elif has("church_door"):
				TSfx.play(world, "door", -4.0, 0.8)
				world._go_area("church", "door", true)
			else:
				world.start_dialogue("church_door")
		"church_exit":
			TSfx.play(world, "door", -4.0, 0.8)
			world._go_area("street", "from_church", true)
		"family_tree":
			world.start_dialogue("family_tree")
		"old_stone":
			if has("letters_il"):
				world.hud.say(Text.DIALOGUE["s15A_6"])
			else:
				world.start_dialogue("old_stone")
		"portrait":
			if has("letters_it"):
				world.hud.say(Text.DIALOGUE["s15A_11"])
			elif mission() == "name":
				world.start_dialogue("portrait_back")
			else:
				return false
		"front_door":
			if has("part2_over"):
				world.hud.say(Text.INNER["house_tbc"])
			elif mission() == "lock_door":
				world.start_dialogue("lock_door")
			elif mission() == "knock":
				world.start_dialogue("visit")
			else:
				return false
		"house_door":
			if mission() != "shade_home":
				return false
			TSfx.play(world, "door", -4.0)
			e.set_mission("knock")
			world._go_area("house", "from_street", true)
			world._tr_hour = 21.0
			world._tr_hold = 2.6
		"greenhouse_exit":
			var first: bool = chosen() and not has("left_greenhouse")
			e.set_flag("left_greenhouse")
			world._go_area("street", "from_greenhouse", true)
			if first:
				world._tr_hour = 23.5 if fight() else 1.0
		_:
			return super(iid)
	return true

func talk(n) -> bool:
	match n.id:
		"healer":
			return _line(n, "healer", "healer")
		"clerk":
			return _line(n, "clerk", "clerk")
		"sleeper":
			_feed()
			return true
		"thin":
			n.talk_to(world.player.position)
			world.hud.say(Text.DIALOGUE["s16B_2"], "speech", Text.SPEAKERS["thin"])
			return true
		"witness":
			if fight() and world.engine.journal.has("cousins"):
				return _line(n, "witness_cousin", "witness")
			if embrace():
				return _line(n, "witness_here", "witness")
	return super(n)

# ---------------------------------------------------------------- the way

func _in_park() -> bool:
	return world.area.id == "street" and world.player.position.z > FENCE + 0.1 and world.player.position.x > 4.0      # (the market lies that far down too)

func ways() -> Array:
	if not chosen():
		return super()
	var at: String = world.area.id
	if at == "greenhouse":
		return ["greenhouse_exit"]
	if _in_park():
		return ["park_rail_in"]
	var by := {}
	match mission():
		"rest_of_list":                                            # (a story that ended here in pack v2 or v3 goes on)
			by = {"house": ["front_door"]}
		"healer":
			by = {"street": ["apothecary_door"], "house": ["front_door"]}
		"church":
			by = {"street": ["church_door"], "house": ["front_door"], "apothecary": ["apothecary_exit"]}
		"tree":
			by = {"street": ["church_door"], "house": ["front_door"], "church": ["family_tree"]}
		"name":
			var out: Array = []
			if not has("letters_il"):
				out.append("old_stone")
			if not has("letters_it"):
				out.append("house_door")
			by = {"street": out, "house": ["front_door"] if has("letters_it") else ["portrait"]}
		"lock_door":
			by = {"street": ["house_door"], "house": ["front_door"]}
		"home_fed":
			by = {"street": ["house_door"]}
		"noon", "knock":
			by = {"house": ["front_door"]}
		"shade_home":
			by = {"street": ["house_door"], "house": ["front_door"]}
		"bench":
			by = {"street": [] if has("lesson_wary") or fed() else ["npc:sleeper"], "house": ["front_door"]}
	return by.get(at, [])

## What only the compass shows ("at:<spot>" = a place without a light over it).
func further() -> Array:
	if not chosen() or _in_park():
		return []
	match world.area.id:
		"apothecary":
			return ["apothecary_exit"] if has("healed") else ["npc:healer"]
		"church":
			return ["church_exit"] if mission() != "tree" else ["family_tree"]
		"street":
			match mission():
				"rest_of_list":
					return ["at:lit_window"]
				"noon":
					return ["at:in_the_sun"]
				"bench":
					return ["at:lesson_again"]
		"house":
			return ["front_door"] if mission() in ["rest_of_list", "bench"] else []
	return []

func next_place() -> String:
	if not chosen():
		return super()
	match world.area.id:
		"street":
			return {"rest_of_list": "apothecary", "healer": "apothecary", "church": "church"}.get(mission(), "house")
		"house", "church", "apothecary":
			return "street"
	return "street"

## How far behind her he walks: three steps, once she has told him not to go.
func lag() -> float:
	return 2.1 if embrace() and world.area.id == "street" else 1.0

# ---------------------------------------------------------------- scenes

var _sent := []                      # [who, spot]: somebody who walks there by himself

func _send(w, spot: String, through: String = "") -> void:
	if w == null:
		return
	w.path = PackedVector3Array([w.position, world.area.spots[spot][0]])
	if through != "":
		w.path.insert(1, world.area.spots[through][0])
	w._target = 1
	w._wait = 0.0
	w.goes = true
	_sent.append([w, spot])

func _tick_sent() -> void:
	for q in _sent.duplicate():
		if not is_instance_valid(q[0]):
			_sent.erase(q)
		elif q[0].position.distance_to(world.area.spots[q[1]][0]) < 0.25:
			q[0].path = PackedVector3Array()
			q[0]._home = world.area.spots[q[1]][1]
			q[0].goes = false
			q[0].stop()
			_sent.erase(q)

func _put(w, spot: String) -> void:
	if w == null:
		return
	var q: Array = world.area.spots.get(spot, world.area.spawns.get(spot, []))
	if not q.is_empty():
		var at: Vector3 = q[0]
		if world.area.low == 0.0:
			at.y = maxf(at.y, world.area.ground(at))
		w.put(at, q[1])

func before_scene(id: String) -> void:
	super(id)
	var p = world.player
	var him = who("witness")
	match id:
		"healer":
			_put(p, "she_stands")
			_put(him, "witness")
		"clerk":
			_put(p, "church_you")
			_put(him, "church_he")
		"family_tree":
			_put(p, "she_reads")
			_put(him, "witness")
		"clerk_again":
			_put(p, "she_answers")
			_put(him, "witness")
			_put(who("clerk"), "clerk_door")
		"old_stone":
			_put(p, "at_stone")
			_put(him, "yard_witness")
		"portrait_back":
			_put(p, "at_portrait")
		"lilith":
			if world.area.id == "house":
				_put(p, "at_portrait")
				_put(him, "lilith_he")
			elif him != null and him.position.distance_to(p.position) > 2.4:
				him.put(world._beside(1.35), 0.0)
				him.face(p.position)
		"lock_door":
			_put(p, "witness")
			_put(him, "garlic")
		"home_talk":
			_put(p, "garlic")
			_put(him, "witness")
		"noon":
			world.engine.blood = world.engine.max_blood              # she has fed
			if world._pose == "stand":
				world._lie_down("bed")
		"visit":
			_put(p, "at_the_door")
		"lesson":
			_put(p, "lesson")
		"lesson_home":
			_put(p, "garlic")

func after_scene(id: String) -> void:
	super(id)
	if inset != null:
		inset.scope(false)
	match id:
		"home_talk":
			world.engine.with_her = ""                             # (from here on he stays in the house)
		"noon":
			_send(who("witness"), "noon_landing", "noon_door")     # out of the doorway, or she cannot leave
		"clerk":
			_send(who("clerk"), "clerk_away")                      # he shows them the way
		"clerk_again":
			_trace_to = 1.0
		"visit":
			_front = false
			things()
		"lesson":
			world._after(1.2, world._say_alley_hint)               # how to go quietly

func stage(n: String, now: bool = false) -> void:
	var p = world.player
	match n:
		"lamp_out":
			_lamp_out(now)
		"list_down":
			if _lying == null:
				_lying = world.extras.thing("page")
				var q: Array = world.area.spots["list_paper"]
				_lying.transform = Transform3D(Basis(Vector3.UP, PI + 0.12), q[0] + Vector3(0, -0.048, 0))
				world.extras.put(_lying)
			_put(who("healer"), "healer")
		"list_away":
			if _lying != null:
				_lying.queue_free()
				_lying = null
		"prick_her":
			p.who.reach("hand_r", p.global_transform.affine_inverse() * (world.area.spots["drops"][0] + Vector3(-0.18, 0.05, 0.10)), 0.7)
			var h = who("healer")
			h.who.reach("hand_r", h.global_transform.affine_inverse() * (world.area.spots["drops"][0] + Vector3(-0.14, 0.09, -0.02)), 0.8)
		"prick_him":
			p.who.reach("hand_r", null, 0.5)
			var w = who("witness")
			_put(w, "witness_hand")
			w.who.reach("hand_r", w.global_transform.affine_inverse() * (world.area.spots["drops"][0] + Vector3(-0.34, 0.05, 0.10)), 0.8)
			w.who.look(w.position + Vector3(-2.0, 1.5, 1.4))
		"scope":
			for id in ["witness", "healer"]:
				who(id).who.reach("hand_r", null, 0.3)
			_put(who("healer"), "healer_scope")
			_put(who("witness"), "witness")
			if inset != null:
				inset.scope(true, now)
		"scope_off":
			if inset != null:
				inset.scope(false)
			_put(who("healer"), "healer")
		"clerk_points":
			var c = who("clerk")
			c.who.reach("hand_r", c.global_transform.affine_inverse() * (c.position + Vector3(0.55, 1.32, 0.05)), 0.6)
		"two_fingers":
			_trace_to = 1.0
			if now:
				_trace = 0.999
			for q in [["hand_l", HIS], ["hand_r", HERS]]:
				p.who.reach(q[0], p.global_transform.affine_inverse() * (on_tree(q[1]) + Vector3(-0.05, 0.02, 0)), 0.8)
		"hands_off":
			for h in ["hand_l", "hand_r"]:
				p.who.reach(h, null, 0.6)
		"clerk_comes":
			_put(who("clerk"), "clerk_door")
		"letters":
			if inset != null:
				inset.letters(known_letters(), 5.0)
		"letters_all":
			if inset != null:
				inset.letters([0, 1, 2, 3, 4, 5], 0.0)
			if not now:
				TSfx.play(world, "pulse", -4.0, 0.7)
		"letters_away":
			if inset != null:
				inset.letters([], 0.0)
		"portrait_turned":
			_turned = true
			things()
			if not now:
				TSfx.play(world, "creak", -8.0, 1.2)
		"he_locks":
			var w = who("witness")
			w.seated = false
			_put(w, "door_he_tries")
			w.who.reach("hand_r", Vector3(-0.30, 1.20, 0.42), 0.6)
			if not now:
				world._after(0.9, TSfx.play.bind(world, "locked", -6.0))
				world._after(2.3, TSfx.play.bind(world, "locked", -6.0, 0.94))
		"curtsy":
			var l = who("parasol")
			if l != null and not now:
				l.who.look(l.position + l.ahead() * 1.2 + Vector3(0, 0.6, 0))
				l.who.play("Crouch_Idle_Loop", 0.9)
				world._after(1.5, _up_again.bind(l))
		"gone":
			var l = who("parasol")
			if l != null:
				world._npcs.erase(l)
				l.queue_free()
		"he_sits":
			var w = who("witness")
			_put(w, "stairs_sit")
			w.seated = true
			w.who.play("Sitting_Idle_Loop", 0.0 if now else 0.35)
		"he_at_door":
			var w = who("witness")
			w.seated = false
			w.who.idle_clip = "Idle_Loop"
			w.who.play("Idle_Loop", 0.0)
			_put(w, "door_he_tries")
		"noon_up":
			world._stand_up("")
			_put(p, "noon_window")
		"door_wide":
			_front = true
			things()
			if who("thin") == null:
				world._someone("visit_thin", "thin", "thin", {"stare": true, "knows": 2})
				world._someone("visit_grey", "grey", "grey", {"stare": true, "knows": 2})
				world._someone("visit_soldier", "soldier", "soldier", {"stare": true, "knows": 2})
				world._someone("visit_parasol", "parasol", "parasol", {"stare": true, "knows": 2})
				_light(world.area.spots["visit_thin"][0] + Vector3(0.25, 2.05, -0.55), Color(1.0, 0.70, 0.42), 1.2, 3.2)      # her hall lamp on their faces
				_light(world.area.spots["visit_parasol"][0] + Vector3(-0.9, 1.9, -1.3), Color(1.0, 0.72, 0.44), 1.1, 3.0)
			if not now:
				TSfx.play(world, "creak", -6.0, 0.9)
		"to_neck":
			p.who.touch_self("neck", 0.7)
		"parlour":
			_front = false
			things()
			_put(p, "parlour_you")
			for q in [["thin", "thin_sit", true], ["grey", "grey_sit", true], ["soldier", "soldier_stand", false]]:
				var w = who(q[0])
				_put(w, q[1])
				w.seated = q[2]
				w.who.idle_clip = "Idle_Loop"
				w.who.play("Sitting_Idle_Loop" if q[2] else "Idle_Loop", 0.0)
			var l = who("parasol")
			if l != null:
				world._npcs.erase(l)
				l.queue_free()
			_light(Vector3(2.75, world.area.low + 1.9, 3.1), Color(1.0, 0.72, 0.44), 1.9, 5.2)
			if not now:                                            # between the two places: a blink
				_dark = 1.0
				_dark_to = 0.0
				_dark_rate = 1.3
		"seen":
			var l = who("lamplighter")
			l.face(p.position)
			l.stop()
			l.who.look(p.who.head())
			l.who.reach("hand_r", Vector3(-0.10, 1.38, 0.62), 0.25)
			if not now:
				world.rig.shake = 0.7
				world._throb_t = 0.0
			world._after(4.0, _lamplighter_rests)
		"torn":
			var q: Array = world.area.spots["feed"]
			p.put(q[0] + Vector3(-0.62, 0, 0.10), q[1])
			if not now:
				p.who.touch_self("mouth", 0.5)
				world.rig.shake = 1.0
				TSfx.play(world, "breath", -2.0)
				world._after(2.4, _hands_down)
		"gent_comes":
			_put(who("thin"), "teacher_near")
		"gent_writes":
			var g = who("thin")
			g.who.hold("hand_l", world.extras.thing("notebook"))
			g.who.reach("hand_l", Vector3(0.10, 1.16, 0.30), 0.5)
			g.who.reach("hand_r", Vector3(0.0, 1.19, 0.33), 0.5)
		"gone_quiet":
			var s = who("sleeper")
			s.who.gasp = 0.0
			s.who.nod_to = Vector3(0.95, 0.10, -0.30)
			var q: Array = world.area.spots["feed"]
			p.put(q[0] + Vector3(-0.25, 0, 0.10), q[1])
		"close_coat":
			var c: Vector3 = who("sleeper").who.on_body("spine_03", Vector3(0.0, 1.36, 0.14))
			for h in [["hand_l", -0.05], ["hand_r", 0.05]]:
				p.who.reach(h[0], p.global_transform.affine_inverse() * (c + Vector3(0, 0, h[1])), 0.9)
		_:
			super(n, now)

func _up_again(l) -> void:
	if is_instance_valid(l):
		l.who.play("Idle_Loop", 0.8)
		l.who.look(world.player.who.head())

func _lamplighter_rests() -> void:
	var l = who("lamplighter")
	if l != null:
		l.who.reach("hand_r", null, 0.6)

## Which of the six letters she has: L (0) and H (5) from the tree, I and L from the stone, I and T from the picture.
func known_letters() -> Array:
	var out: Array = []
	for q in [["tree_read", 0], ["letters_il", 1], ["letters_il", 2], ["letters_it", 3], ["letters_it", 4], ["tree_read", 5]]:
		if has(q[0]):
			out.append(q[1])
	return out

# ---------------------------------------------------------------- pictures

const SHOTS3 := {
	"street_light:n1": "", "street_light:n3": "window", "street_light:n4": "window",
	"healer:n5": "counter_her", "healer:n6": "lamps", "healer:n9": "list", "healer:n17": "window_pots", "healer:n22": "finger", "healer:n23": "finger", "healer:n24": "finger_him",
	"healer:n34": "her_eats", "healer:n36": "counter_her",
	"church_door:n1": "church_up", "clerk:n7": "both_no", "clerk:n8": "nave",
	"family_tree:n9": "tree_all", "family_tree:n10": "tree_his", "family_tree:n11": "tree_his", "family_tree:n12": "tree_hers", "family_tree:n13": "tree_climb",
	"family_tree:n17": "tree_top", "family_tree:n18": "tree_top",
	"clerk_again:n21": "", "clerk_again:n24": "",
	"old_stone:n2": "stone", "old_stone:n3": "stone_girl", "old_stone:n4": "", "old_stone:n6": "stone_name",
	"portrait_back:n7": "portrait", "portrait_back:n8": "portrait_back", "portrait_back:n9": "portrait_back", "portrait_back:n10": "portrait_near", "portrait_back:n11": "portrait_letters",
	"lock_door:n19": "he_locks",
	"parasol_lamp:n3": "parasol", "parasol_lamp:n4": "parasol_near", "parasol_lamp:n5": "parasol", "parasol_lamp:n6": "only_lamp",
	"home_talk:n8": "he_on_stairs", "home_talk:n11": "he_at_door", "home_talk:n12": "he_at_door", "home_talk:n13": "he_on_stairs",
	"noon:n1": "sun_hand", "noon:n2": "sun_hand", "noon:n3": "noon_him", "noon:n4": "noon_her",
	"visit:n2": "three", "visit:n3": "three", "visit:n4": "thin_door", "visit:n5": "her_door", "visit:n7": "thin_door", "visit:n8": "thin_door", "visit:n9": "far_parasol", "visit:n21": "parlour",
	"lesson:n1": "bench", "lesson:n2": "round", "lesson:n3": "sleeper",
	"lesson_seen:n4": "seen", "lesson_seen:n5": "",
	"fed_lives:n10": "torn", "fed_lives:n11": "sleeper", "fed_lives:n12": "gent", "fed_lives:n13": "gent",
	"fed_dies:n14": "sleeper", "fed_dies:n15": "coat", "fed_dies:n16": "gent", "fed_dies:n17": "bench_empty",
	"lesson_home:n18": "he_waits", "lesson_home:n22": "he_waits",
}

func shot(scene: String, node: String, spk: String) -> bool:
	var key := scene + ":" + node
	if not SHOTS3.has(key):
		if world.area.id == "greenhouse":
			return super(scene, node, spk)
		picture = ""
		return super(scene, node, spk) if SHOTS.has(key) else false
	var n: String = SHOTS3[key]
	if n == "" or n == picture:
		picture = n
		return n != ""
	var q := _picture3(n)
	picture = n if not q.is_empty() else ""
	if q.is_empty():
		return false
	world.rig._cut(q[0], q[1], q[2], q[3] if q.size() > 3 else 0.10)
	world.rig._shot["fixed"] = true
	if n == "tree_climb":                                 # up along the two branches, to where they are one
		world.rig._shot["aim"] = _climb.bind(world._t)
	if n in HIDES:
		world.rig._shot["hide"] = true
	return true

const HIDES := ["tree_his", "tree_hers", "tree_climb", "tree_top", "tree_letters", "stone_girl", "stone_name", "portrait_near", "portrait_letters", "sleeper", "list", "he_on_stairs", "three", "thin_door", "far_parasol"]

func _climb(t0: float) -> void:
	var u := smoothstep(0.0, 1.0, (world._t - t0 - 0.6) / 5.0)
	var mid := (on_tree(HIS) + on_tree(HERS)) * 0.5
	var s: Dictionary = world.rig._shot
	s.to = mid.lerp(on_tree(MEET), u)
	s.from = (mid + Vector3(-1.55, 0.18, 0)).lerp(on_tree(MEET) + Vector3(-1.05, -0.18, 0), u)
	s.fov = lerpf(50.0, 40.0, u)

func _picture3(n: String) -> Array:
	var up := Vector3.UP
	var a = world.area
	var p = world.player
	var her: Vector3 = p.who.head() if world._pose != "stand" else p.position + up * 1.56
	var him = who("witness")
	match n:
		"her_street":
			return [her + Vector3(1.05, 0.02, -0.70), her + Vector3(-0.05, -0.12, 0.0), 40.0]
		"window":
			return [Vector3(41.2, 1.72, 0.9), Vector3(46.6, 1.75, -5.8), 40.0, 0.22]
		"counter_her":
			var h: Vector3 = who("healer").who.head()
			return [h + Vector3(-0.42, 0.02, 1.30), h + Vector3(0.02, -0.08, 0), 36.0]
		"lamps":
			return [Vector3(2.05, 1.62, 3.55), Vector3(3.35, 1.36, 0.8), 52.0]
		"list":
			return [Vector3(2.62, 1.58, 2.86), a.spots["list_paper"][0], 34.0, 0.25]
		"window_pots":
			return [Vector3(1.75, 1.35, 4.45), Vector3(0.98, 0.98, 5.62), 42.0, 0.18]
		"finger":
			return [Vector3(1.22, 1.64, 1.80), Vector3(2.66, 1.16, 2.22), 46.0, 0.12]
		"finger_him":
			var h: Vector3 = him.who.head()
			return [h + Vector3(0.95, 0.05, -0.72), h + Vector3(0.10, -0.12, 0.0), 40.0]
		"her_eats":
			return [her + Vector3(-0.30, 0.04, -0.98), her - up * 0.05, 36.0]
		"church_up":
			return [Vector3(105.9, 1.25, -14.6), Vector3(103.8, 3.4, -20.5), 58.0]
		"both_no":
			var m: Vector3 = (her + him.who.head()) * 0.5
			var d: Vector3 = who("clerk").who.head() - m
			d.y = 0.0
			return [m + d.normalized() * 1.75 + up * 0.03, m - up * 0.06, 44.0]
		"nave":
			return [Vector3(6.2, 1.85, 4.6), Vector3(20.5, 1.75, 3.9), 58.0, 0.05]
		"tree_all":
			return [Vector3(23.35, 1.72, 4.62), Vector3(27.0, 1.82, 3.92), 56.0, 0.08]
		"tree_his":
			return [on_tree(HIS) + Vector3(-0.72, 0.14, 0.16), on_tree(HIS), 34.0, 0.15]
		"tree_hers":
			return [on_tree(HERS) + Vector3(-0.72, 0.14, -0.16), on_tree(HERS), 34.0, 0.15]
		"tree_climb":
			var mid := (on_tree(HIS) + on_tree(HERS)) * 0.5
			return [mid + Vector3(-1.55, 0.18, 0), mid, 50.0, 0.0]
		"tree_top":
			return [on_tree(TOP) + Vector3(-1.15, -0.30, 0.12), on_tree(TOP) - up * 0.05, 40.0, 0.14]
		"tree_letters":
			return [on_tree(TOP) + Vector3(-0.55, -0.05, 0.0), on_tree(TOP), 30.0, 0.20]
		"stone":
			return [Vector3(121.0, 1.62, -15.75), Vector3(123.5, 1.05, -16.6), 48.0, 0.12]
		"stone_girl":
			return [Vector3(122.42, 1.12, -16.42), Vector3(123.45, 0.80, -16.10), 44.0, 0.15]
		"stone_name":
			return [Vector3(122.60, 0.86, -16.68), Vector3(123.45, 0.40, -16.72), 34.0, 0.18]
		"portrait":
			var m: Vector3 = a.interact("portrait").mark
			return [m + Vector3(1.62, 0.06, 0.62), m + Vector3(0, -0.06, 0), 38.0, 0.15]
		"portrait_back":
			var m: Vector3 = a.interact("portrait").mark
			return [m + Vector3(1.05, 0.05, -0.30), m, 40.0, 0.12]
		"portrait_near":
			var m: Vector3 = a.interact("portrait").mark
			return [m + Vector3(0.62, 0.10, 0.04), m + Vector3(0, 0.08, 0), 38.0, 0.10]
		"portrait_letters":
			var m: Vector3 = a.interact("portrait").mark
			return [m + Vector3(0.52, -0.16, -0.05), m + Vector3(-0.06, -0.225, -0.06), 32.0, 0.12]
		"he_locks":
			return [Vector3(6.95, a.low + 1.62, 3.55), Vector3(8.25, a.low + 1.18, 5.75), 46.0, 0.10]
		"parasol", "parasol_near", "only_lamp":
			var q: Vector3 = a.spots["parasol_night"][0]
			var from := q + Vector3(3.5, 1.42, 2.9)
			if n == "parasol_near":
				var l = who("parasol")
				var h: Vector3 = l.who.head() if l != null else q + up * 1.55
				return [h + Vector3(1.10, -0.05, 0.42), h - up * 0.05, 36.0]
			return [from, q + Vector3(0.15, 1.28, 0), 40.0, 0.10]
		"he_on_stairs":
			var q: Vector3 = a.spots["stairs_sit"][0]
			return [q + Vector3(-1.45, 1.28, 2.35), q + Vector3(-0.05, 0.78, 0.0), 42.0]
		"he_at_door":
			return [Vector3(7.05, a.low + 1.55, 3.30), Vector3(8.20, a.low + 1.35, 5.6), 44.0, 0.10]
		"sun_hand":
			var h: Vector3 = p.who.bone("hand_r")
			_stripe(h)
			return [h + Vector3(0.30, 0.55, 0.62), h, 38.0, 0.20]
		"noon_him":
			var h: Vector3 = him.who.head()
			var d := her - h
			d.y = 0.0
			d = d.normalized()
			_in_the_sun(her)
			return [h + d * 1.55 + d.cross(up) * 0.45 - up * 0.10, h - up * 0.09, 38.0]
		"noon_her":
			_in_the_sun(her)
			return [her + Vector3(1.35, 0.02, -0.95), her - up * 0.18, 44.0]
		"three":
			return [Vector3(8.42, a.low + 1.54, 3.75), Vector3(8.13, a.low + 1.28, 7.0), 41.0, 0.12]
		"thin_door":
			var h: Vector3 = who("thin").who.head()
			return [h + Vector3(0.16, 0.02, -1.62), h + Vector3(0.0, -0.10, 0.0), 40.0, 0.10]
		"her_door":
			return [her + Vector3(-0.30, 0.04, 1.05), her + Vector3(0.02, -0.09, 0), 40.0, 0.10]
		"far_parasol":
			var q: Vector3 = a.spots["visit_parasol"][0]
			return [Vector3(8.20, a.low + 1.62, 7.30), q + Vector3(0.05, 1.32, 0), 46.0, 0.12]
		"parlour":
			return [Vector3(5.45, a.low + 1.72, 1.55), Vector3(1.9, a.low + 0.95, 3.6), 58.0, 0.06]
		"bench":
			return [Vector3(93.0, 1.75, -0.85), Vector3(99.2, 0.95, 0.05), 34.0, 0.10]
		"round":
			var l = who("lamplighter")
			if l == null:
				return []
			return [Vector3(96.3, 1.8, -0.9), l.position + up * 1.2, 34.0, 0.04]
		"sleeper":
			var h: Vector3 = who("sleeper").who.head()
			return [h + Vector3(0.98, 0.02, 0.62), h - up * 0.10, 36.0, 0.12]
		"seen":
			var l = who("lamplighter")
			var h: Vector3 = l.who.head()
			var d: Vector3 = p.position - l.position
			d.y = 0.0
			d = d.normalized()
			return [h + d * 1.5 + d.cross(up) * 0.35, h - up * 0.10, 40.0]
		"torn":
			return [her + Vector3(1.0, -0.02, 0.85), her - up * 0.08, 42.0]
		"coat":
			var h: Vector3 = who("sleeper").who.head()
			return [h + Vector3(1.15, 0.02, 0.75), h + Vector3(-0.12, -0.18, 0), 42.0, 0.12]
		"gent":
			var h: Vector3 = who("thin").who.head()
			var d := her - h
			d.y = 0.0
			d = d.normalized()
			return [h + d * 1.15 + d.cross(up) * 0.42, h - up * 0.08, 38.0]
		"bench_empty":
			return [Vector3(103.6, 1.35, 2.6), Vector3(99.0, 0.95, -0.1), 38.0, -0.25]
		"he_waits":
			var q: Vector3 = a.spots["stairs_sit"][0]
			return [q + Vector3(-0.55, 1.05, 1.75), q + Vector3(0.0, 1.02, 0.0), 40.0, 0.12]
	return []

## The stripe of sun on her hand: a narrow beam from the gap in the curtains.
func _stripe(hand: Vector3) -> void:
	if _beam != null:
		return
	_beam = SpotLight3D.new()
	_beam.light_color = Color(1.0, 0.90, 0.70)
	_beam.light_energy = 14.0
	_beam.spot_range = 5.0
	_beam.spot_angle = 2.6
	_beam.spot_angle_attenuation = 0.25
	_beam.spot_attenuation = 0.4
	_beam.position = hand + Vector3(0.15, 1.05, 2.2)
	world.extras.put(_beam)
	_beam.look_at(hand + Vector3(0, 0.02, -0.02))

func _in_the_sun(her: Vector3) -> void:
	if _sunny == null:
		_sunny = _light(her + Vector3(-0.35, 0.35, 0.95), Color(1.0, 0.93, 0.78), 2.6, 2.6)

# ---------------------------------------------------------------- the ends

## FIGHT: a man across the road. EMBRACE: away from the two of them, down the hall.
func ending() -> bool:
	var a = world.area
	if not has("part2_over") or a.id != "house":
		return super()
	if embrace():
		world.rig._cut(Vector3(8.75, a.low + 1.50, 3.30), Vector3(9.15, a.low + 1.05, 1.75), 46.0, -0.72)
		return true
	var s = world._someone("silver", "silver", "silver", {})
	var q: Vector3 = a.spots["silver"][0]
	_light(q + Vector3(0.10, 2.55, -0.45), Color(1.0, 0.74, 0.44), 1.6, 4.4)
	world.rig._cut(q + Vector3(-1.95, 1.50, -3.60), q + Vector3(0.25, 1.22, 0.0), 40.0, 0.30)
	world.rig._shot["hide"] = true
	s.who.reach("hand_r", Vector3(-0.05, 1.18, 0.15), 0.7)
	world._after(1.6, _watch_out.bind(s))
	world._after(3.9, _click.bind(s))
	world._after(5.4, _walks_off.bind(s))
	return true

func _watch_out(s) -> void:
	if is_instance_valid(s):
		s.who.hold("hand_r", world.extras.thing("watch"))
		s.who.reach("hand_r", Vector3(-0.06, 1.24, 0.34), 0.8)
		s.who.look(s.position + s.ahead() * 0.5 + Vector3(0, 1.1, 0))

func _click(s) -> void:
	if is_instance_valid(s):
		TSfx.play(world, "tick", 2.0, 0.8)
		s.who.look(Vector3(8.14, world.area.low + 1.6, 6.0))

func _walks_off(s) -> void:
	if not is_instance_valid(s):
		return
	s.who.drop("hand_r")
	s.who.reach("hand_r", null, 0.6)
	s.who.look(Vector3.INF)
	var tw: Tween = s.create_tween()
	tw.tween_property(s, "rotation:y", PI * 0.5, 0.8)
	tw.parallel().tween_callback(s.who.walk_at.bind(1.3))
	tw.tween_property(s, "position:x", s.position.x + 7.5, 5.6)

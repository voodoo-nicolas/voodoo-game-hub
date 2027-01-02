extends "res://scripts/games/turned2/turned2_act3.gd"

## Turned (3D), phase 3 of the big game (docs/turned2/PHASE3_SCRIPT.md): Monday and Tuesday evening.
##   FIGHT    the man with the silver watch at her door, the dose, Santa Lucia at first light, the question under the clock
##   EMBRACE  the fourth one who did not come home, the silver in his side, "we accept"
## After that she may go where she likes: the clock runs, her bed lets her choose the hour, the cab goes to the harbour.
## The city round it (errands, finds, the market's people) is turned2_city.gd; it is asked first, whatever the story does.

const City = preload("res://scripts/games/turned2/turned2_city.gd")

## Planned by turned2_act4_rooms.gd: the work places of the new quarter, the houses with a story, and the three homes all the households share.
const NEW_ROOMS := ["library", "institute", "sanatorium", "mill", "hunter_home", "vampires", "research", "devotees", "home_a", "home_b", "home_c"]

const KITCHEN := Vector3(11.34, 0.0, 3.45)            # where she stands at the table (y: the ground floor)
const STEPS := Vector3(-24.7, 0.0, 41.2)               # by the chain, over the canal steps
const LUCIA := Vector3(-23.75, 0.13, 42.78)
## The fourth one's blood on the market: by the sacks, at a post of the hall, on the quay. Between them, single drops.
const WOUND := Vector3(0.100, 1.13, 0.103)                # on the resting body
const TRAIL := [Vector3(-6.0, 0, 24.7), Vector3(-15.4, 0, 30.2), Vector3(-22.6, 0, 37.0)]
const DROPS := [Vector3(-7.6, 0, 25.6), Vector3(-9.6, 0, 26.9), Vector3(-11.9, 0, 28.4), Vector3(-13.8, 0, 29.6), Vector3(-16.9, 0, 31.9), Vector3(-18.6, 0, 33.4), Vector3(-20.3, 0, 35.0), Vector3(-23.3, 0, 38.1),
	Vector3(-23.9, 0, 39.0), Vector3(-24.5, 0, 39.8), Vector3(-25.0, 0, 40.4), Vector3(-25.5, 0, 40.8)]
const WATCHERS := [Vector3(-30.6, 0, 35.4), Vector3(-34.6, 0, 37.2), Vector3(-29.4, 0, 32.6)]

var city
var _flower: Node3D = null            # Santa Lucia, behind the chain
var _blood: Array = []                # the trail: [node, material]
var _ash: Node3D = null
var _shard: Node3D = null            # the silver in the hurt one's side
var _gift: Node3D = null             # the watch in the handkerchief, on her palm
var _table: Node3D = null             # what lies on the kitchen table
var _went := false                    # part 3 is on its way (the screen is going black)

func _init(p_world) -> void:
	super(p_world)
	city = City.new(p_world, self)

func part3() -> bool:
	return has("part3")

func roams() -> bool:
	return has("part3_over")

## The clock runs again: once the story lets her go, and in the race home before the sun.
func time_runs() -> bool:
	return roams() or mission() == "home_sun"

## Are the covered ways to the new quarter open? (while the story leads her by the hand their gates are shut)
func ways_open() -> bool:
	return roams()

func link_open(n: String) -> bool:
	return roams() or super(n)

func clear() -> void:
	super()
	city.clear()
	_flower = null
	_blood = []
	_ash = null
	_table = null
	_went = false

# ---------------------------------------------------------------- people and things

func people() -> bool:
	var r := _people()
	city.fill()
	return r

func runs_inside() -> bool:
	return roams() and world.area.id != "house"

func title() -> String:
	return city.folk.title() if roams() else super()

func _people() -> bool:
	if not part3():
		return super.people()
	if city.folk.mine(world.area.id):                          # they have hours now, and homes to go to (turned2_folk.gd)
		return true
	var a = world.area
	match a.id:
		"house":
			var said: bool = super.people()
			if not world.dlg.active:
				_off_the_stairs()
			if fight():
				_lay_table()
			return said
		"street":
			var talking: String = world.dlg.scene_id if world.dlg.active else ""
			for q in city.STREET:
				if world.level > 0 or q[2] != "":
					var w = world._someone(q[0], q[1], q[2], q[3])
					w.set_meta("when", q[4])
			match mission():
				"first_light", "home_sun":
					_put_lucia()
				"clock_nine":
					world._someone("under_clock", "silver", "silver", {"stare": true, "knows": 2})
				"blood3", "water3":
					_put_trail()
					_put_hurt()
				"clock3":
					_put_thin()
			if talking == "p3_hurt" and who("hurt") == null:
				_put_hurt()
			return true
	return super.people()

func _put_thin() -> void:
	var t = world._someone("under_clock", "thin", "thin", {"stare": true, "knows": 2})
	t.who.hold("hand_l", world.extras.thing("notebook"))
	t.who.reach("hand_l", Vector3(0.10, 1.16, 0.30), 0.1)

func shown() -> Dictionary:
	var s := super()
	s.merge(city.shown(), true)
	return s

func things() -> void:
	super()
	city.light_lamps()

## Santa Lucia: blue, and no bigger than a fingernail, between two wet stones.
func _put_lucia() -> void:
	var x = world.extras
	_flower = Node3D.new()
	var blue: StandardMaterial3D = x._mat(Color(0.20, 0.36, 0.92), 0.55)
	blue.emission_enabled = true
	blue.emission = Color(0.10, 0.20, 0.75)
	blue.emission_energy_multiplier = 0.5
	var green: StandardMaterial3D = x._mat(Color(0.16, 0.30, 0.16), 0.8)
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 6
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 7:
		var at := Vector3(r.randf_range(-0.11, 0.11), 0, r.randf_range(-0.05, 0.05))
		var tall := r.randf_range(0.05, 0.10)
		var lean := Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.5, 0.0))
		x._part(_flower, x._tube(0.0016, 0.0012, tall), green, at + Vector3(0, tall * 0.5, 0), lean)
		var top := at + Basis.from_euler(lean) * Vector3(0, tall * 0.5, 0) + Vector3(0, tall * 0.5, 0)
		for p in 5:
			var a := TAU * p / 5.0 + i
			var mi := MeshInstance3D.new()
			mi.mesh = ball
			mi.material_override = blue
			mi.transform = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3(0, 0, 1), 0.35) * Basis.from_scale(Vector3(0.0125, 0.0022, 0.0085)), top + Vector3(cos(a), 0.25, sin(a)) * 0.0075)
			_flower.add_child(mi)
		x._part(_flower, x._tube(0.0022, 0.0022, 0.003), x._mat(Color(0.96, 0.92, 0.66), 0.8), top + Vector3(0, 0.002, 0))
	for i in 5:                                              # its leaves on the stone
		var leaf := MeshInstance3D.new()
		leaf.mesh = ball
		leaf.material_override = green
		leaf.transform = Transform3D(Basis(Vector3.UP, i * 1.3) * Basis.from_scale(Vector3(0.055, 0.006, 0.022)), Vector3(cos(i * 1.3) * 0.03, 0.004, sin(i * 1.3) * 0.02))
		_flower.add_child(leaf)
	_flower.position = LUCIA
	_flower.visible = has("lucia_waited")
	x.put(_flower)

## The blood on the stones: she sees it because she smells it, so it is a little brighter than it should be.
func _put_trail() -> void:
	var x = world.extras
	var spots := []
	for p in TRAIL:
		spots.append([p, 0.30])
	for p in DROPS:
		spots.append([p, 0.085])
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for q in spots:
		var n := Node3D.new()
		var m: StandardMaterial3D = x._mat(Color(0.16, 0.004, 0.006), 0.12)
		m.emission_enabled = true
		m.emission = Color(0.55, 0.01, 0.015)
		m.emission_energy_multiplier = 0.20
		for i in (7 if q[1] > 0.2 else 3):
			var a := r.randf() * TAU
			var s: float = q[1] * r.randf_range(0.25, 1.0) * (1.0 if i == 0 else 0.5)
			x._part(n, x._tube(s, s * 0.96, 0.003), m, Vector3(cos(a), 0, sin(a)) * q[1] * (0.0 if i == 0 else r.randf_range(0.6, 1.5)) + Vector3(0, 0.0015 * i, 0))
		for c in n.get_children():
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.position = q[0]
		n.position.y = world.area.ground(q[0]) + 0.014
		x.put(n)
		_blood.append([n, m])

## The fourth one: on the stones by the railing, half sitting, grey round the silver.
func _put_hurt() -> void:
	if has("ended_fourth") and not world.dlg.active:
		return
	var q: Array = world.area.spots["by_rail"]
	world.area.spots["hurt"] = [q[0] + Vector3(0.0, 0.0, -0.30), PI * 0.5]
	var h = world._someone("hurt", "newspaper", "hurt", {"knows": 2})
	h.who.hair.set_shader_parameter("tone", Color(0.30, 0.28, 0.26))
	h.who.skin.set_shader_parameter("pale", 0.85)
	_lay(h)
	h.who.gasp = 0.45
	h.who.gasp_rate = 1.6
	h.who.nod_to = Vector3(0.12, 0.45, 0.0)
	h.who.nod = h.who.nod_to
	h.set_meta("when", "any")
	_silver_in(h)

## The hunter's piece of silver in his side, and what it has made of the skin and cloth round it.
func _silver_in(h) -> void:
	var x = world.extras
	var s: Skeleton3D = h.who.skel
	var at := BoneAttachment3D.new()
	s.add_child(at)
	at.bone_name = "spine_02"
	_shard = Node3D.new()
	at.add_child(_shard)
	_shard.transform = s.get_bone_global_rest(s.find_bone("spine_02")).affine_inverse() * Transform3D(Basis.IDENTITY, WOUND)
	var ball := SphereMesh.new()
	ball.radial_segments = 14
	ball.rings = 7
	var rr := RandomNumberGenerator.new()
	rr.seed = 3
	for i in 12:                                              # burnt cloth, darker towards the middle; ash-grey right round the silver
		var mi := MeshInstance3D.new()
		var far := 0.0 if i == 0 else rr.randf_range(0.012, 0.036)
		var turn := rr.randf() * TAU
		mi.mesh = ball
		mi.material_override = x._mat(Color(0.30, 0.29, 0.28) if i == 0 else Color(0.050, 0.042, 0.040) * rr.randf_range(0.8, 1.6), 1.0)
		var wide := 0.034 if i == 0 else rr.randf_range(0.028, 0.050)
		mi.transform = Transform3D(Basis(Vector3.UP, 0.55) * Basis.from_scale(Vector3(wide, wide * 1.15, 0.026 if i == 0 else 0.022)), Vector3(cos(turn) * far, sin(turn) * far * 1.2, 0.006 - cos(turn) * far * 0.45 - (0.0 if i == 0 else 0.003)))
		_shard.add_child(mi)
	var pin := Node3D.new()
	pin.name = "Pin"                                        # as long as a finger, a head at its end like a coffin nail's
	_shard.add_child(pin)
	var silver: StandardMaterial3D = x._mat(Color(0.90, 0.92, 0.96), 0.18, 1.0)
	silver.emission_enabled = true
	silver.emission = Color(0.42, 0.52, 0.70)
	silver.emission_energy_multiplier = 0.10
	x._part(pin, x._tube(0.0048, 0.0030, 0.072), silver, Vector3(0.016, 0.010, 0.040), Vector3(PI * 0.5 - 0.25, 0.40, 0))
	x._part(pin, x._tube(0.0074, 0.0074, 0.0050), silver, Vector3(0.030, 0.019, 0.074), Vector3(PI * 0.5 - 0.25, 0.40, 0))

## The kitchen table on the evening of the first dose, and ever after: the mortar, what is left of the herbs.
func _lay_table() -> void:
	var x = world.extras
	_table = Node3D.new()
	var stone: StandardMaterial3D = x._mat(Color(0.52, 0.50, 0.46), 0.75)
	x._part(_table, x._tube(0.052, 0.082, 0.075), stone, Vector3(0, 0.0375, 0))
	x._part(_table, x._tube(0.070, 0.066, 0.004), x._mat(Color(0.12, 0.20, 0.09), 0.5), Vector3(0, 0.073, 0))
	x._part(_table, x._tube(0.017, 0.010, 0.165), stone, Vector3(0.045, 0.115, 0.01), Vector3(0.25, 0, -0.65))
	for i in 3:
		var l: Node3D = x.thing("leaf")
		l.position = Vector3(-0.22 + i * 0.05, -0.075, 0.05 - i * 0.03)
		l.rotation = Vector3(-0.5, 0.4 + i * 0.7, 0)
		_table.add_child(l)
	var g: Node3D = x.thing("garlic")
	g.position = Vector3(-0.33, -0.02, -0.12)
	_table.add_child(g)
	for i in 4:                                              # nightshade: four berries, black and shining
		var b := SphereMesh.new()
		b.radius = 0.0075
		b.height = 0.015
		x._part(_table, b, x._mat(Color(0.03, 0.01, 0.04), 0.08), Vector3(0.17 + 0.025 * (i % 2), 0.0075, 0.06 + 0.02 * i))
	var m: Vector3 = world.area.interact("table").mark
	_table.position = Vector3(m.x, world.area.low + 0.98 - 0.0, m.z)
	_table.position.y = m.y
	x.put(_table)

# ---------------------------------------------------------------- arriving somewhere

func arrive() -> void:
	super()
	city.arrive()

func ready() -> bool:
	var r := _ready()
	city.ready()
	return r

func _ready() -> bool:
	if not part3():
		return super.ready()
	things()
	var a: String = world.area.id
	if a == "house":
		if mission() == "knock3" and not has("knocked3"):
			world.engine.set_flag("knocked3")
			if fight():
				for i in 3:
					world._after(0.2 + i * 0.95, TSfx.play.bind(world, "knock", -5.0))
				_say.append("s17A_1")
			else:
				_say.append("s17B_1")
		return true
	if a == "street":
		_with_him()
		if roams() and not has("day_after") and not city.dark():
			world.engine.set_flag("day_after")
			_say.append("sY_41")
		return true
	if a == "harbor" or city.folk.mine(a):
		return true
	return super.ready()

## Part 2 is over and she is alone with it: the screen goes black, and it is Monday evening.
func _begin_part3() -> void:
	var e = world.engine
	_went = true
	e.set_flag("part3")
	e.set_flag("tbc2_said")
	e.set_mission("knock3")
	world._go_area("house", "parlour" if fight() else "bedside", true)
	world._tr_hour = 19.5 if fight() else 20.5
	world._tr_hold = 3.6
	world._after(0.0, world.hud.banner.bind(Text.DIALOGUE["sZ_1"], 4.2))

func _due() -> String:
	if not part3():
		return super()
	if world.area.id != "street":
		return ""
	var at: Vector3 = world.player.position
	match mission():
		"first_light":
			if has("lucia_waited") and not has("lucia_seen"):
				return "p3_dawn"
		"clock_nine", "clock3":
			if not has("clock_met") and at.distance_to(world.area.spots["under_clock"][0]) < 5.2:
				return "p3_clock" if fight() else "p3_accept"
		"water3":
			if not has("found_fourth") and at.distance_to(world.area.spots["by_rail"][0]) < 4.0:
				return "p3_hurt"
	return ""

func tick(delta: float) -> void:
	var e = world.engine
	if world.mode == "play" and has("part2_over") and not part3() and not _went and world.area.id == "house":
		e.set_flag("tbc2_said")                                # (what turned2_act3.gd said here before there was a part 3)
		if _late > 1.2 and _say.is_empty() and not world.hud.caption_busy():
			_begin_part3()
			return
	if world.mode == "play" and part3() and world.area.id == "street" and mission() == "water3" and _due() == "p3_hurt" and world.hud.caption_busy():
		_say = []                                              # (he speaks into her thought: she stands before him)
		world.hud.clear_caption()
	super(delta)
	if embrace() and roams() and world.mode == "play":         # she has to live of something: a day and a night, and half of it is gone
		e.draining = T.f("bite.blood_per_hour") / City.Folk.HOUR
		if e.blood < e.max_blood * 0.5 and not has("thirst_told") and not world.hud.caption_busy():
			e.set_flag("thirst_told")
			_say.append_array(["sH_420", "sH_421"])
	city.tick(delta)
	var look = world.look
	look.clear_eyes = move_toward(look.clear_eyes, 1.0 if "lucia" in e.ingredients else 0.0, delta * 0.35)
	if fight() and e.dose_day > 0 and e.dose_due() and e.tolerance_bonus > 0.0:
		e.tolerance_bonus = 0.0                                # the watch has run down, and she notices
		TSfx.play(world, "tick", 0.0, 0.8)
		_say.append("sZ_25")
	for q in _blood:
		q[1].emission_energy_multiplier = 0.30 + 0.16 * sin(world._t * 2.6)
	if world.mode == "play" and world.area.id == "street" and mission() == "blood3":
		_follow_blood()
	if roams() and not has("tbc3_said") and world.mode == "play" and _late > 1.6 and not world.hud.caption_busy():
		e.set_flag("tbc3_said")
		world.hud.say(Text.INNER["house_tbc"], "inner", "", 5.0)

func _follow_blood() -> void:
	var her: Vector3 = world.player.position
	for i in TRAIL.size():
		var f := "blood3_%d" % i
		if has(f) or i > 0 and not has("blood3_%d" % (i - 1)) and her.distance_to(TRAIL[i]) > 2.0:
			continue
		if her.distance_to(TRAIL[i]) < 2.7:
			for j in i + 1:
				world.engine.set_flag("blood3_%d" % j)
			_say.append(["s17B_11", "s17B_12", "s17B_13"][i])
			if i == TRAIL.size() - 1:
				world.engine.set_mission("water3")
			return

# ---------------------------------------------------------------- what A does

func hidden(iid: String) -> bool:
	var h: int = city.hidden(iid)
	if h >= 0:
		return h == 1
	if iid == "canal_steps":
		return mission() != "first_light" or has("lucia_seen")
	if iid == "park_gate" and part3():
		return true
	return super(iid)

## The thirst on the screen: also when it is a long time since the last one.
func want() -> float:
	if embrace() and roams() and world.mode == "play" and world.engine.blood < world.engine.max_blood * 0.3:
		return 0.45 * (1.0 - world.engine.blood / (world.engine.max_blood * 0.3))
	return super()

func verb_for(iid: String) -> String:
	if part3():
		match iid:
			"table":
				return "dose" if mission() == "dose3" or fight() and roams() and world.engine.dose_due() else ""
			"front_door":
				return "door"
	return super(iid)

func mute(n) -> bool:
	if city.mute(n):
		return true
	if n.has_meta("pid"):
		return false
	if n.id == "hurt":
		return not has("saved_fourth")
	return super(n)

func interact(iid: String) -> bool:
	if city.interact(iid):
		return true
	var e = world.engine
	if not part3():
		return super(iid)
	match iid:
		"canal_steps":
			world.start_dialogue("p3_wait")
		"table":
			if not fight() or not has("dose_ready") and mission() != "dose3":
				return super(iid)
			if mission() == "dose3":
				world.start_dialogue("p3_dose")
			elif e.dose_due():
				e.take_dose()
				world.hud.say(Text.DIALOGUE["s17A_21"])
				TSfx.play(world, "tick", 0.0, 0.8)
				world.player.who.hold("hand_r", world.extras.thing("glass"))
				world.player.who.reach("hand_r", Vector3(-0.02, 1.44, 0.16), 0.6)
				world._after(2.2, _hands_down)
				world.save_game()
			else:
				world.hud.say(Text.DIALOGUE["sZ_26"])
		"front_door":
			if mission() == "knock3":
				world.start_dialogue("p3_silver" if fight() else "p3_parasol")
			elif fight() and roams() and e.dose_due() and not city.dark() and not has("due_told:%d" % e.dose_day):
				e.set_flag("due_told:%d" % e.dose_day)         # (once a dose: the second time the door opens)
				world.hud.say(Text.DIALOGUE["sZ_25"])
			else:
				TSfx.play(world, "door", -4.0)
				world._go_area("street", "from_house", true)
		"house_door":
			TSfx.play(world, "door", -4.0)
			if mission() == "home_sun":
				e.set_mission("clock_nine")
				world._go_area("house", "from_street", true)
				world._tr_hour = 20.6
				world._tr_hold = 3.6
				world._after(0.0, world.hud.banner.bind(Text.DIALOGUE["sZ_27"], 4.2))
			else:
				world._go_area("house", "from_street", true)
		_:
			return super(iid)
	return true

func talk(n) -> bool:
	if roams() and city.folk.talk(n):                          # at home, at work, on the way: their own words
		return true
	if part3():
		match n.id:
			"silver":
				return _line(n, "silver", "silver")
			"hurt":
				world.hud.say(Text.NPC_LINES["hurt"]["all"], "speech", Text.SPEAKERS["hurt"])
				return true
			"thin":
				return false
			"flowers":
				if mission() == "ask_flower":
					return world.start_dialogue("p3_flower")
			"witness":
				if roams():
					return _line(n, "witness_else" if fight() else "witness_night", "witness")
	if city.talk(n):
		return true
	return super(n)

# ---------------------------------------------------------------- the way

func ways() -> Array:
	if not part3():
		return super()
	if world.area.id == "greenhouse":
		return ["greenhouse_exit"]
	if _in_park():
		return ["park_rail_in"]
	var street: Array = {"ask_flower": ["npc:flowers"], "first_light": ["canal_steps"], "home_sun": ["house_door"], "clock_nine": ["npc:silver"], "clock3": ["npc:thin"],
		"knock3": ["house_door"], "dose3": ["house_door"]}.get(mission(), [])
	var home: Array = ["table"] if fight() and roams() and world.engine.dose_due() else []
	var by := {"street": street, "house": {"knock3": ["front_door"], "dose3": ["table"]}.get(mission(), home if mission() == "" else ["front_door"])}
	if street == ["npc:flowers"] and who("flowers") == null:      # (she comes to her stall when somebody comes to the market)
		by["street"] = []
	return by.get(world.area.id, [])

func further() -> Array:
	if not part3():
		return super()
	if _in_park():
		return []
	match world.area.id:
		"house":
			return ["front_door"] if mission() != "" else []
		"apothecary":
			return ["apothecary_exit"]
		"street":
			match mission():
				"ask_flower":
					return ["at:flowers"]
				"blood3":
					return ["at:trail"]
				"water3":
					return ["at:by_rail"]
	return []

func next_place() -> String:
	if not part3():
		return super()
	return "house" if world.area.id == "street" else "street"

func lag() -> float:
	return super() if not part3() else 1.0

# ---------------------------------------------------------------- scenes

## Between two places in the middle of a scene: a blink.
func blink() -> void:
	_dark = 1.0
	_dark_to = 0.0
	_dark_rate = 1.6

## Him beside her, and both of them looking the same way.
func _him_beside(side: float, back: float = 0.25) -> void:
	var him = who("witness")
	if him == null:
		return
	var p = world.player
	var f: Vector3 = p.ahead()
	var at: Vector3 = p.position + f.cross(Vector3.UP) * side - f * back
	at.y = world.area.ground(at)
	him.put(at, p.yaw)

func before_scene(id: String) -> void:
	super(id)
	if id.begins_with("q_"):
		city.before_scene(id)
		return
	if not id.begins_with("p3_"):
		return
	var a = world.area
	var p = world.player
	var low: float = a.low
	match id:
		"p3_silver", "p3_parasol":
			_put(p, "at_the_door")
			_put(who("witness"), "witness")
		"p3_dose":
			p.put(KITCHEN + Vector3(0, low, 0), PI * 0.5)
			p.face(a.interact("table").mark)
			var w = who("witness")
			if w != null:
				w.seated = false
				w.put(KITCHEN + Vector3(-0.10, low, -1.35), 0.9)
		"p3_wait":
			pass
		"p3_dawn":
			p.put(STEPS + Vector3(0.45, a.ground(STEPS), 0.35), 0.35)
			_him_beside(-1.15, 0.45)
			if _flower == null:
				_put_lucia()
			_flower.visible = true
		"p3_clock", "p3_accept":
			var q: Array = a.spots["under_clock"]
			var f := Vector3(sin(q[1]), 0, cos(q[1]))
			var her: Vector3 = q[0] + f * 1.75
			her.y = a.ground(her)
			p.put(her, q[1] + PI)
			if id == "p3_clock":
				_him_beside(1.05, -0.35)
				var him = who("witness")
				if him != null:
					him.face(q[0])
		"p3_hurt":
			var h: Vector3 = a.spots["by_rail"][0]
			p.put(h + Vector3(0.35, 0, -1.75), 0.0)
			_light(h + Vector3(-0.75, 1.30, -0.75), Color(0.70, 0.78, 1.0), 0.55, 3.0)      # what the water gives back of the moon

func after_scene(id: String) -> void:
	super(id)
	city.after_scene(id)
	_gift_away()
	match id:
		"p3_silver", "p3_parasol":
			_front = false
			things()
			_leave_by_door()
		"p3_dose":
			world.engine.set_flag("dose_ready")
			var w = who("witness")
			_put(w, "witness")
			if w != null and world._follower == null:
				w.stand("Idle_Loop")
		"p3_hurt":
			world._stand_up("")

## Whoever stood on her doorstep is gone.
func _leave_by_door() -> void:
	for id in ["silver", "parasol"]:
		var v = who(id)
		if v != null:
			world._npcs.erase(v)
			v.queue_free()

func stage(n: String, now: bool = false) -> void:
	if city.stage(n, now):
		return
	var p = world.player
	var a = world.area
	match n:
		"p3_door":
			_front = true
			things()
			var v := "silver" if fight() else "parasol"
			if who(v) == null:
				world._someone("visit_thin", v, v, {"stare": true, "knows": 2})
				if fight():
					_light(a.spots["visit_thin"][0] + Vector3(0.25, 2.05, -0.55), Color(1.0, 0.70, 0.42), 1.2, 3.2)
				else:                                             # (under a parasol: from below its rim)
					_light(a.spots["visit_thin"][0] + Vector3(0.62, 1.62, -1.05), Color(1.0, 0.72, 0.46), 0.75, 3.2)
			if not now:
				TSfx.play(world, "creak", -6.0, 0.9)
		"p3_hat":
			var s = who("silver")
			s.who.reach("hand_r", Vector3(-0.10, 1.76, 0.16), 0.5)
			s.who.nod_to = Vector3(0.38, 0, 0)
			if not now:
				world._after(1.6, _hat_down.bind(s))
			else:
				_hat_down(s)
		"p3_watch":
			var s = who("silver")
			s.who.nod_to = Vector3.ZERO
			p.who.reach("hand_r", Vector3(-0.08, 1.12, 0.40), 0.4, Vector3.UP, Vector3(0.25, 0, 1))
			_gift_away()
			_gift = world.extras.thing("watch_gift")
			world.extras.put(_gift)
			_gift.global_transform = p.global_transform * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.08, 1.142, 0.41))
			if not now:
				s.who.reach("hand_l", Vector3(0.05, 1.10, 0.62), 0.35)
				world._after(1.3, s.who.reach.bind("hand_l", null, 0.7))
				TSfx.play(world, "tick", 0.0)
		"p3_door_shut":
			_gift_away()
			_front = false
			things()
			_leave_by_door()
			if not now:
				TSfx.play(world, "door_close", -4.0)
		"p3_table":
			pass
		"p3_drinks":
			if not now:
				world.extras._burn = 1.0
				world.rig.shake = 0.6
				world._after(1.0, TSfx.play.bind(world, "breath", -4.0))
		"p3_press":
			p.who.drop("hand_r")
			p.who.hold("hand_l", world.extras.thing("watch"))
			p.who.reach("hand_l", Vector3(0.09, 1.18, 0.30), 0.5)
			p.who.reach("hand_r", Vector3(0.03, 1.21, 0.31), 0.6)
			if not now:
				world._after(0.9, TSfx.play.bind(world, "locked", -14.0, 2.2))
		"p3_rest":
			for h in ["hand_l", "hand_r"]:
				p.who.reach(h, null, 0.5)
				p.who.drop(h)
		"p3_blue":
			if _flower != null:
				_flower.visible = true
		"p3_drops":
			if not now:
				p.who.touch_self("eyes", 0.7)
				TSfx.play(world, "burn", -14.0, 1.6)
				world._after(2.6, _hands_down)
			else:
				world.look.clear_eyes = 1.0
		"p3_far", "p3_coat":
			_hands_down()
			if n == "p3_far":
				city.barge()
			if n == "p3_coat":
				var w = who("witness")
				if w != null:
					w.who.reach("hand_r", Vector3(-0.20, 1.35, 0.42), 0.4)
					world._after(3.0, w.who.reach.bind("hand_r", null, 0.5))
		"p3_nine":
			world.clock.hour = 21.0 - city.FAST / 60.0 + 0.004
			var s = who("silver")
			if s != null:
				s.who.hold("hand_r", world.extras.thing("watch"))
				s.who.reach("hand_r", Vector3(-0.06, 1.24, 0.34), 0.5)
				if not now:
					world._after(3.2, _watch_down.bind(s))
				else:
					_watch_down(s)
		"p3_kneel":
			var h: Vector3 = a.spots["by_rail"][0]
			a.spots["kneel"] = [h + Vector3(-0.18, 0, -0.86), 0.0]
			_kneel()
			p.who.look(p.position + Vector3(0, 1.95, 1.0))        # his face, not the stones (her eyes are lower now than where she looks from)
		"p3_pull":
			_kneel()
			var h = who("hurt")
			p.who.look(p.position + Vector3(0, 1.45, 1.0))
			if h != null:
				p.who.reach("hand_r", p.global_transform.affine_inverse() * (h.who.on_body("spine_02", WOUND + Vector3(0.03, 0.02, 0.07))), 0.5)
			if not now:
				world.rig.shake = 0.8
				world._after(1.0, TSfx.play.bind(world, "burn", -3.0))
				world._after(2.0, TSfx.play.bind(world, "breath", -2.0))
		"p3_better":
			p.who.look(p.position + Vector3(0, 1.95, 1.0))
			p.who.reach("hand_r", Vector3(-0.20, 0.52, 0.46), 0.5)
			_pin_away()
			var h = who("hurt")
			if h != null:
				h.who.skin.set_shader_parameter("pale", 0.45)
				h.who.gasp = 0.12
				h.who.nod_to = Vector3(0.02, 0.62, 0.0)
				h.who.reach("hand_r", null, 0.8)
			if not now:
				TSfx.play(world, "water", -26.0)
				world.player.who.burn(0.4)
		"p3_push":
			_kneel()
			var h = who("hurt")
			if h != null:
				var at: Vector3 = h.who.on_body("spine_02", WOUND + Vector3(0.02, 0.01, 0.04))
				p.who.look(p.position + Vector3(0, 1.45, 1.0))
				p.who.reach("hand_r", p.global_transform.affine_inverse() * at, 0.5)
				if not now:
					world._after(1.6, _pin_away)
				var into: Basis = h.global_transform.basis.inverse()      # his hand lies on hers, from above
				h.who.reach("hand_r", h.global_transform.affine_inverse() * (at + Vector3(0.0, 0.075, -0.02)), 0.7, into * Vector3(0, -1, 0.15), into * Vector3(-0.5, 0, -0.85))
		"p3_ash":
			_hands_down()
			var h = who("hurt")
			if h != null:
				_empty(h, now)
			if not now:
				TSfx.play(world, "death", -8.0, 1.2)
				TSfx.play(world, "leaves", -14.0)
		"p3_up":
			_hands_down()
			world._stand_up("")
			var h: Vector3 = a.spots["by_rail"][0]
			p.put(h + Vector3(0.35, 0, -1.75), 0.0)
			world.engine.set_mission("clock3")
			if who("thin") == null:
				_put_thin()
		"p3_bows":
			var t = who("thin")
			t.who.nod_to = Vector3(0.55, 0, 0)
			t.who.drop("hand_l")
			t.who.reach("hand_l", null, 0.4)
			t.who.reach("hand_r", Vector3(-0.08, 1.30, 0.22), 0.6)
			if not now:
				world._after(3.0, _straight.bind(t))
		"p3_clicks":
			var i := 0
			for at in WATCHERS:
				a.spots["watcher_%d" % i] = [at, atan2(a.spots["under_clock"][0].x - at.x, a.spots["under_clock"][0].z - at.z)]
				var s = world._someone("watcher_%d" % i, "silver", "silver", {})
				s.set_meta("when", "any")
				if i > 0:
					s.who._root.scale *= [1.0, 1.04, 0.95][i]
					s.who.hair.set_shader_parameter("tone", [Color.BLACK, Color(0.32, 0.20, 0.10), Color(0.42, 0.40, 0.38)][i])
				s.who.hold("hand_r", world.extras.thing("watch"))
				s.who.reach("hand_r", Vector3(-0.06, 1.24, 0.34), 0.1)
				if not now:
					world._after(0.1 + i * 0.85, TSfx.play.bind(world, "locked", -6.0 - i * 3.0, 2.1 - i * 0.12))
				i += 1
		_:
			super(n, now)

func _pin_away() -> void:
	if _shard != null and is_instance_valid(_shard):
		(_shard.get_node("Pin") as Node3D).visible = false

func _gift_away() -> void:
	if _gift != null and is_instance_valid(_gift):
		_gift.queue_free()
		_hands_down()
	_gift = null

func _hat_down(s) -> void:
	if is_instance_valid(s):
		s.who.reach("hand_r", Vector3(-0.04, 1.24, 0.24), 0.8)

func _watch_down(s) -> void:
	if is_instance_valid(s):
		s.who.drop("hand_r")
		s.who.reach("hand_r", null, 0.5)

func _straight(t) -> void:
	if is_instance_valid(t):
		t.who.nod_to = Vector3.ZERO
		t.who.reach("hand_r", null, 0.6)

## What is left of him: his clothes sink down where he sat, with nobody in them, and ash lies at the collar and in the sleeves.
func _empty(h, now: bool) -> void:
	var x = world.extras
	var nothing := StandardMaterial3D.new()
	nothing.albedo_color = Color(0, 0, 0, 0)
	nothing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var mi: MeshInstance3D = h.who.body
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		if m != null and m.resource_name in ["skin", "eyes", "hair"]:
			mi.set_surface_override_material(i, nothing)
	h.who.gasp = 0.0
	h.who.reach("hand_r", null, 0.5)
	if _shard != null and is_instance_valid(_shard):
		_shard.visible = false
	_ash = Node3D.new()
	_ash.position = h.position
	x.put(_ash)
	var ends := [h.who.head(), h.who.bone("hand_r"), h.who.bone("hand_l"), h.who.on_body("spine_03", Vector3(0, 1.40, 0.10))]
	var flat: Vector3 = h.who._root.scale
	flat.y *= 0.17
	if now:
		h.who._root.scale = flat
		h.who.propped = 0.12
	else:
		var tw: Tween = h.create_tween().set_parallel()
		tw.tween_property(h.who._root, "scale", flat, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(h.who, "propped", 0.12, 1.1)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 7
	ball.rings = 4
	var grey: StandardMaterial3D = x._mat(Color(1, 1, 1), 1.0)
	grey.vertex_color_use_as_albedo = true
	ball.material = grey
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = ball
	mm.instance_count = 220
	var rr := RandomNumberGenerator.new()
	rr.seed = 4
	for i in mm.instance_count:
		var c: Vector3 = ends[[0, 0, 1, 2, 3][i % 5]] - h.position
		var far: float = absf(rr.randfn(0.0, 0.13))
		var turn := rr.randf() * TAU
		var size := rr.randf_range(0.010, 0.042) * (1.0 - minf(far * 1.6, 0.6))
		var p := Vector3(c.x + cos(turn) * far, 0.004 + maxf(0.0, 0.05 - far * 0.4) * rr.randf(), c.z + sin(turn) * far)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(size * 1.5, size * 0.45, size)), p))
		var g := rr.randf_range(0.26, 0.55)
		mm.set_instance_color(i, Color(g, g * 0.98, g * 0.95))
	var im := MultiMeshInstance3D.new()
	im.multimesh = mm
	im.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ash.add_child(im)
	world._npcs.erase(h)
	h.reparent(x._here)

# ---------------------------------------------------------------- pictures

const SHOTS4 := {
	"p3_silver:n2": "door_two", "p3_silver:n3": "her_door", "p3_silver:n4": "door_near", "p3_silver:n5": "", "p3_silver:n6": "door_two", "p3_silver:n7": "door_near", "p3_silver:n8": "door_hat",
	"p3_silver:n9": "door_near", "p3_silver:c1": "her_door", "p3_silver:n11": "door_near", "p3_silver:n13": "door_near", "p3_silver:n14": "palm", "p3_silver:n15": "door_near",
	"p3_silver:n16": "door_two", "p3_silver:n17": "",
	"p3_dose:n18": "table_down", "p3_dose:n21": "dose_watch",
	"p3_wait:n6": "steps", "p3_dawn:n10": "canal_dawn", "p3_dawn:n11": "lucia", "p3_dawn:n12": "her_eyes", "p3_dawn:n13": "barge", "p3_dawn:n15": "sun_quay",
	"p3_clock:n1": "clock_wide", "p3_clock:n4": "clock_her", "p3_clock:n18": "clock_up",
	"p3_parasol:n2": "door_two", "p3_parasol:n3": "her_door", "p3_parasol:n4": "door_near", "p3_parasol:n5": "door_two", "p3_parasol:n6": "door_near", "p3_parasol:n7": "her_door", "p3_parasol:n8": "door_two",
	"p3_parasol:n9": "", "p3_parasol:n10": "",
	"p3_hurt:n1": "rail_wide", "p3_hurt:n3": "hurt_near", "p3_hurt:n4": "silver_near", "p3_hurt:n5": "hurt_near", "p3_hurt:n6": "hurt_near", "p3_hurt:n8": "silver_near", "p3_hurt:n9": "hurt_near", "p3_hurt:n10": "hurt_near",
	"p3_hurt:n12": "hurt_near", "p3_hurt:n14": "silver_near", "p3_hurt:n15": "hurt_near", "p3_hurt:n16": "ash", "p3_hurt:n17": "canal_dawn",
	"p3_accept:n1": "clock_wide", "p3_accept:n13": "clock_her", "p3_accept:n17": "thin_bows", "p3_accept:n18": "clicks", "p3_accept:n19": "",
	"q_letters:n1": "board", "q_letters:n3": "board", "q_letter_tower:n13": "tower_door", "q_letter_tower:n16": "clock_up", "q_lamp_quay:n5": "bench_quay", "q_lamp_quay:n9": "bench_quay",
	"q_duke_found:n4": "duke", "q_duke_found:n5": "duke", "q_duke_found:n6": "duke", "q_duke_found:n7": "duke", "q_duke_home:n12": "", "q_organ_back:n9": "organ", "q_organ_back:n11": "organ",
	"q_flour_boy:n4": "sacks",
}
const HIDES4 := ["table_down", "lucia", "barge", "clock_up", "board", "door_near", "ash"]

func shot(scene: String, node: String, spk: String) -> bool:
	var key := scene + ":" + node
	if not scene.begins_with("p3_") and not scene.begins_with("q_"):
		return super(scene, node, spk)
	if scene == "p3_hurt" and not SHOTS4.has(key):             # (he lies down: the camera's own rules want people who stand)
		return _show("hurt_her")
	var mine: Array = city.errands.shot(scene, node, spk) if scene.begins_with("q_") else []
	if not mine.is_empty():
		if picture != mine[0]:
			picture = mine[0]
			world.rig._cut(mine[1], mine[2], mine[3], mine[4])
			world.rig._shot["fixed"] = true
			world.rig._shot["hide"] = mine[0] in ["bird", "row", "crate"] or city.errands.on_stage
		return true
	if picture == "portrait" and node in ["d1", "b1", "b2"]:
		return true
	if not SHOTS4.has(key):
		picture = ""
		return false
	return _show(SHOTS4[key])

func _show(n: String) -> bool:
	if n == "" or n == picture:
		picture = n
		return n != ""
	var q := _picture4(n)
	if q.is_empty():
		q = _picture3(n)
	picture = n if not q.is_empty() else ""
	if q.is_empty():
		return false
	world.rig._cut(q[0], q[1], q[2], q[3] if q.size() > 3 else 0.10)
	world.rig._shot["fixed"] = true
	if n in HIDES4:
		world.rig._shot["hide"] = true
	return true

func _picture4(n: String) -> Array:
	var up := Vector3.UP
	var a = world.area
	var p = world.player
	var her: Vector3 = p.who.head() if world._pose != "stand" else p.position + up * 1.56
	match n:
		"door_two":
			return [Vector3(8.55, a.low + 1.58, 3.55), Vector3(8.10, a.low + 1.34, 7.0), 40.0, 0.12]
		"door_near", "door_hat":
			var v = who("silver") if who("silver") != null else who("parasol")
			if v == null:
				return []
			var h: Vector3 = v.position + up * 1.60
			return [h + Vector3(0.20, 0.02, -1.35 if n == "door_near" else -1.75), h - up * (0.10 if n == "door_near" else 0.22), 38.0, 0.12]
		"palm":
			var m: Vector3 = p.global_transform * Vector3(-0.08, 1.16, 0.42)
			return [p.global_transform * Vector3(-0.44, 1.50, 0.16), m, 34.0, 0.14]
		"table_down":
			var m: Vector3 = a.interact("table").mark
			return [m + Vector3(-0.62, 0.62, 0.12), m + up * 0.04, 40.0, 0.16]
		"dose_watch":
			return [her + p.ahead() * 0.95 + p.ahead().cross(up) * 0.45 + up * 0.10, her - up * 0.20, 40.0, 0.12]
		"steps":
			return [Vector3(-26.6, 1.75, 39.7), Vector3(-23.6, 0.30, 43.2), 48.0, 0.10]
		"canal_dawn":
			return [Vector3(-27.6, 1.95, 38.7), Vector3(-15.0, 1.4, 52.0), 58.0, 0.05]
		"lucia":
			return [LUCIA + Vector3(-0.17, 0.23, -0.36), LUCIA + up * 0.055, 30.0, 0.30]
		"her_eyes":
			return [her + p.ahead() * 0.72 + p.ahead().cross(up) * 0.28, her - up * 0.02, 34.0, 0.10]
		"barge":
			return [Vector3(-35.7, 1.62, 41.8), Vector3(-39.5, -0.98, 46.9), 56.0, 0.20]
		"sun_quay":
			return [her + p.ahead() * 1.15 + p.ahead().cross(up) * 0.55, her - up * 0.07, 40.0, 0.06]
		"clock_wide":
			var q: Array = a.spots["under_clock"]
			return [q[0] + Vector3(9.2, 0.95, 7.4), q[0] + Vector3(-1.2, 5.6, -1.6), 62.0, 0.06]
		"clock_her":
			var o = who("silver") if fight() else who("thin")
			if o == null:
				return []
			var f: Vector3 = (o.position - p.position).normalized()
			return [her + f * 1.10 + f.cross(up) * 0.45, her - up * 0.06, 38.0, 0.12]
		"clock_up":
			return [Vector3(-33.6, 1.45, 30.6), Vector3(-41.6, 12.4, 26.4), 50.0, 0.04]
		"rail_wide":
			return [Vector3(-23.3, 1.62, 38.6), Vector3(-26.0, 0.55, 41.4), 46.0, 0.10]
		"hurt_near":
			var h = who("hurt")
			if h == null:
				return []
			var at: Vector3 = h.who.head()
			return [at + Vector3(0.55, 0.34, -1.05), at - up * 0.04, 38.0, 0.12]
		"silver_near":
			var h = who("hurt")
			if h == null:
				return []
			var at: Vector3 = h.who.on_body("spine_02", WOUND)
			return [at + Vector3(-0.42, 0.50, -0.34), at, 32.0, 0.12]
		"hurt_her":
			var h = who("hurt")
			var to: Vector3 = h.who.head() if h != null else a.spots["by_rail"][0]
			var f := (to - her)
			f.y = 0.0
			f = f.normalized()
			return [her + f * 0.92 + f.cross(up) * -0.42 - up * 0.30, her - up * 0.04, 40.0, 0.10]
		"ash":
			var at: Vector3 = _ash.position if _ash != null else a.spots["by_rail"][0]
			return [at + Vector3(1.25, 1.05, -1.35), at + up * 0.05, 42.0, 0.14]
		"thin_bows":
			var t = who("thin")
			if t == null:
				return []
			var f: Vector3 = (p.position - t.position).normalized()
			return [p.position + up * 1.62 - f * -0.55 + f.cross(up) * 0.52, t.position + up * 1.30, 42.0, 0.08]
		"clicks":
			return [Vector3(-37.2, 1.58, 28.0), Vector3(-31.4, 1.20, 35.2), 38.0, 0.18]
		"board":
			return [Vector3(-18.7, 1.55, 14.5), Vector3(-18.7, 1.42, 12.5), 46.0, 0.22]
		"tower_door":
			return [Vector3(-40.9, 1.55, 31.4), Vector3(-42.6, 1.95, 27.1), 46.0, 0.10]
		"bench_quay":
			return [Vector3(-31.2, 1.60, 37.0), Vector3(-34.0, 0.95, 39.7), 44.0, 0.08]
		"duke":
			if city._duke.is_empty():
				return []
			var d: Vector3 = (city._duke.node as Node3D).position
			var f: Vector3 = p.position - d
			f.y = 0.0
			f = f.normalized()
			return [d + f * 1.55 + f.cross(up) * 0.85 + up * 0.72, d + up * 0.42, 46.0, 0.10]
		"organ":
			return [Vector3(-42.7, 1.62, 32.7), Vector3(-44.8, 1.10, 30.6), 48.0, 0.10]
		"sacks":
			return [Vector3(-8.1, 1.72, 24.4), Vector3(-5.4, 0.78, 22.9), 46.0, 0.14]
	return []

# ---------------------------------------------------------------- the ends

func ending() -> bool:
	if not roams():
		return super()
	picture = ""
	if fight():                                               # up from the three of them to the clock that gives them time
		world.rig._cut(Vector3(-34.2, 1.7, 35.8), Vector3(-41.2, 9.6, 27.0), 54.0, -0.35)
	else:                                                     # over the shoulders of those who watch her
		world.rig._cut(Vector3(-29.0, 1.95, 38.6), Vector3(-39.2, 2.6, 29.2), 44.0, -0.07)
	return true

func after_ending() -> void:
	super()
	if not roams():
		return
	for id in ["silver", "silver", "silver", "silver", "thin", "hurt"]:
		var s = who(id)
		if s != null and s != world._follower:
			world._npcs.erase(s)
			s.queue_free()
	if world._follower != null and world.engine.with_her == "":
		world._follower.queue_free()
		world._follower = null
		world._fol_state = "off"
	world.engine.set_mission("")
	_late = 0.0

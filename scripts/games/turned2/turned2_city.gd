extends RefCounted

## Turned (3D): the city round the story (docs/turned2/CITY_SCRIPT.md): the Market Quarter's gate and its people, the first
## five errands, twelve pressed flowers, eight cuttings, seven cats, the cab to the harbour, the tower clock, pigeons.
## The other six errands, the pages, the moths and the tin soldiers are in turned2_errands.gd (this module asks it first);
## what the map in the notebook wants to know is at the end of this file.
## Nothing of it decides anything in the story. turned2_act4.gd owns it and asks it first.
##
## How far an errand is stands in the engine (quests: "go" = asked, "then" = go back, "done..."), what she has found in
## engine.found. The market is open until somebody follows her on Friday, and again from the third part of the story on.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const Market = preload("res://scripts/games/turned2/turned2_market.gd")
const Extras = preload("res://scripts/games/turned2/turned2_extras.gd")
const Finds = preload("res://scripts/games/turned2/turned2_finds.gd")
const Errands = preload("res://scripts/games/turned2/turned2_errands.gd")
const Folk = preload("res://scripts/games/turned2/turned2_folk.gd")
const Hatches = preload("res://scripts/games/turned2/turned2_hatches.gd")
const Shelters = preload("res://scripts/games/turned2/turned2_shelters.gd")
const Marks = preload("res://scripts/games/turned2/turned2_marks.gd")
const Bite = preload("res://scripts/games/turned2/turned2_bite.gd")
const Beasts = preload("res://scripts/games/turned2/turned2_beasts.gd")
const People := "res://games/turned2/people/"

const LAMPS := ["lamp_shops", "lamp_cabs", "lamp_quay"]
const LEAVES := ["leaf_tower", "leaf_hall", "leaf_quay"]
const FAST := 4.0                     # minutes the tower clock is fast
const DARK := [19.0, 5.6]             # from ... to: "after dark"

## Who is on the market: [spot or path, figure, name, how they stand, when, [hair, how tall] to tell two of a kind apart]
const FOLK := [
	["grinder", "grinder", "grinder", {}, "any"],
	["flowers", "flowers", "flowers", {}, "any"],
	["cabman", "coachman", "cabman", {}, "any"],
	["by_pump", "boy", "boy", {}, "any"],
	["market_baker", "baker", "mk_baker", {}, "day"],
	["market_books", "patron2", "mk_books", {"clip": "Idle_FoldArms_Loop"}, "day"],
	["grain_dealer", "patron1", "dealer", {}, "dealer"],
	["paper_boy", "boy", "paper_boy", {}, "day", [Color(0.36, 0.17, 0.07), 1.05]],
	["reader", "washer", "reader", {}, "day"],
	["mk_lamplighter", "lamplighter", "lamplighter", {"clip": "Idle_Rail_Loop"}, "night"],
	["bench_quay", "docker", "bench_man", {"sit": true}, "bench"],
	["flour_boy", "boy", "thief", {}, "thief", [Color(0.06, 0.045, 0.04), 0.93]],
	["mk_round", "gent", "", {}, "day"],
	["mk_shops", "widow", "", {}, "day"],
]
const FOLK_MORE := [                   # from level 1 up
	["mk_quay", "maid", "", {}, "day"],
	["mk_cross", "newspaper", "", {}, "day"],
	["mk_barrow", "docker", "", {}, "day", [Color(0.10, 0.07, 0.05), 0.97, Color(0.80, 0.86, 0.72)]],
]
## Her own street once the story lets her go where she likes.
const STREET := [
	["vendor", "vendor", "vendor", {}, "day"],
	["coachman", "coachman", "coachman", {}, "day"],
	["lamplighter", "lamplighter", "lamplighter", {"clip": "Idle_Rail_Loop"}, "day"],
	["newspaper", "newspaper", "newspaper", {}, "day"],
	["maid", "maid", "", {}, "day"],
	["gent", "gent", "", {}, "any"],
	["widow", "widow", "", {}, "any"],
]

const RED := Color(0.62, 0.06, 0.05)
## The pressed flowers: where, and [petals, how many, the middle]. (The daisy is the boy's.)
const FLOWERS := {
	"street": {
		"snowdrop": [Vector3(5.1, 0.14, -4.75), Color(0.92, 0.95, 0.92), 3, Color(0.55, 0.70, 0.45)],
		"ivy": [Vector3(30.9, 0.0, -11.6), Color(0.13, 0.27, 0.12), 5, Color(0.20, 0.34, 0.16)],
		"pansy": [Vector3(62.8, 0.14, -4.9), Color(0.32, 0.12, 0.42), 5, Color(0.90, 0.72, 0.16)],
		"rosemary": [Vector3(107.2, 0.0, 8.9), Color(0.42, 0.50, 0.68), 7, Color(0.26, 0.36, 0.24)],
		"foxglove": [Vector3(112.6, 0.0, -18.4), Color(0.66, 0.24, 0.46), 4, Color(0.94, 0.84, 0.86)],
		"chrysanthemum": [Vector3(119.4, 0.0, -13.3), Color(0.94, 0.92, 0.84), 12, Color(0.86, 0.80, 0.48)],
		"violet": [Vector3(-27.0, 0.0, 37.2), Color(0.27, 0.16, 0.50), 5, Color(0.88, 0.80, 0.42)],
		"forget": [Vector3(-20.2, 0.0, 41.2), Color(0.38, 0.56, 0.82), 5, Color(0.92, 0.80, 0.30)],
		"lavender": [Vector3(-48.6, 0.0, 23.2), Color(0.46, 0.36, 0.66), 8, Color(0.36, 0.42, 0.34)],
		"marigold": [Vector3(-21.4, 0.0, 26.6), Color(0.94, 0.52, 0.07), 11, Color(0.72, 0.30, 0.05)],
	},
	"harbor": {"poppy": [Vector3(50.4, 0.0, 2.4), Color(0.78, 0.09, 0.06), 4, Color(0.05, 0.04, 0.05)]},
}
const CUTTINGS := {
	"street": {
		"camera": Vector3(20.6, 0.14, 5.0), "hand": Vector3(50.2, 0.14, -5.0), "paris": Vector3(74.9, 0.0, -15.8), "electric": Vector3(110.4, 0.0, -8.2),
		"wireless": Vector3(-11.6, 0.0, 41.0), "airship": Vector3(-47.4, 0.0, 28.0), "pavement": Vector3(-38.6, 0.0, 14.1),
	},
	"harbor": {"radium": Vector3(30.4, 0.0, -4.4)},
}
## The cats: where, which way they look, their coat.
const CATS := {
	"street": [
		[Vector3(13.6, 0.14, -5.0), 0.5, Color(0.045, 0.040, 0.042)],
		[Vector3(34.0, 0.0, 4.9), PI, Color(0.30, 0.17, 0.08)],
		[Vector3(115.6, 0.0, -12.4), 0.2, Color(0.20, 0.20, 0.21)],
		[Vector3(-35.0, 0.0, 33.6), 0.7, Color(0.62, 0.58, 0.52)],
		[Vector3(-18.6, 0.0, 40.6), 2.8, Color(0.10, 0.075, 0.06)],
		[Vector3(-22.8, 0.0, 14.0), 0.1, Color(0.36, 0.22, 0.12)],
	],
	"harbor": [[Vector3(16.4, 0.0, -4.6), 0.4, Color(0.05, 0.05, 0.055)]],
	"works": [
		[Vector3(47.8, 0.0, 78.5), 0.3, Color(0.075, 0.065, 0.06)],
		[Vector3(66.4, 0.0, 68.6), 1.4, Color(0.40, 0.25, 0.13)],
		[Vector3(101.2, 0.0, 43.4), -0.6, Color(0.66, 0.63, 0.60)],
	],
}
## The first number of the cats of a place (a cat keeps its number for good: it stands in saved games).
const CAT_FROM := {"street": 0, "harbor": 6, "works": 7}
const DUKE_AT := Vector3(113.4, 0.0, -15.6)
const DUKE_HOME := Vector3(-35.2, 0.0, 18.9)
const BED := Vector3(1.55, 0.0, 3.05)
const LEAF_AT := {"leaf_tower": Vector3(-40.4, 0.0, 29.0), "leaf_hall": Vector3(-28.4, 0.0, 26.7), "leaf_quay": Vector3(-30.6, 0.86, 41.86)}
const PIGEONS := [Vector3(-33.6, 0, 19.0), Vector3(-34.5, 0, 18.4), Vector3(-32.8, 0, 19.8), Vector3(-35.1, 0, 20.1), Vector3(-26.5, 0, 34.0), Vector3(-25.6, 0, 34.7), Vector3(-26.9, 0, 35.1), Vector3(-15.2, 0, 32.0), Vector3(-14.6, 0, 31.2)]

var world                             # turned2_world.gd
var act                               # turned2_act4.gd
var errands                           # turned2_errands.gd
var folk                              # turned2_folk.gd: everybody's homes and hours, once she may go where she likes
var bite                              # turned2_bite.gd: she feeds on strangers, and what comes of it
var shelters                          # where she lies down by day (turned2_shelters.gd)
var marks                             # the drop and the star over their heads (turned2_marks.gd)
var beasts                            # turned2_beasts.gd: dogs, cats on their way, rats

var _todo: Array = []                 # people of the market who are still to come
var _todo_t := 0.0
var _asked := false                   # their figures are being read from the disk
var _tick := 0.0
var _wait := {}                       # somebody whose hour has changed while she looks: seconds
var _nodes := {}                      # "flower:ivy" ... -> [Node3D, glint]
var _lines: Array = []                # what she thinks next, one after the other: [text, kind, name]
var _glint: ShaderMaterial = null
var _duke := {}
var _trail: Array = []
var _cats: Array = []                 # {"id", "node", "eyes", "tail", "blink", "run"}
var _birds: Array = []
var _bird_mats: Array = []
var _organ: AudioStreamPlayer = null
var _organ_id := ""
var _bell_h := -1
var _been := 0.0

func _init(p_world, p_act) -> void:
	world = p_world
	act = p_act
	errands = Errands.new(p_world, self)
	folk = Folk.new(p_world, self)
	bite = Bite.new(p_world, self)
	shelters = Shelters.new(p_world, self)
	marks = Marks.new(p_world, self)
	beasts = Beasts.new(p_world, self)

func has(f: String) -> bool:
	return world.engine.has_flag(f)

func quest(id: String) -> String:
	return world.engine.quest(id)

## Is the gate of the market open?
func open() -> bool:
	return has("part3") or not has("bar_thrown")

func dark() -> bool:
	return world.clock.hour >= DARK[0] or world.clock.hour < DARK[1]

func market_side(p: Vector3) -> bool:
	return p.x < -8.0 and p.z > 5.3 or p.x < -12.5

# ---------------------------------------------------------------- coming and going

func clear() -> void:
	if world.area != null:
		world.area.extra = []
	_todo = []
	_asked = false
	_wait = {}
	_nodes = {}
	_duke = {}
	_trail = []
	_cats = []
	_birds = []
	_organ = null
	_organ_id = ""
	errands.clear()
	folk.clear()
	bite.clear()
	marks.clear()
	beasts.clear()

## A place has been built (or come back to). The people of her street are there already.
func fill() -> void:
	var id: String = world.area.id
	if id == "house":
		if has("part3_over"):
			_use("bed", BED, "sleep", 0.95, 0.55)
		errands.fill()
		return
	if id == "harbor" and has("part3_over"):
		world._someone("cabman", "coachman", "cabman", {})
	if id == "street" and open():
		if not folk.on():
			_todo = FOLK.duplicate()
			_todo.append_array(errands.folk())
			if world.level > 0:
				_todo.append_array(FOLK_MORE)
		for n in world._npcs:                                   # the one lamplighter: by day in her street, after dark on the market
			if n.id == "lamplighter" and not n.has_meta("when"):
				n.set_meta("when", "day")
		_letters()
		_put_duke()
		_put_birds()
	if id in ["street", "works", "harbor"]:
		_put_finds(id)
	if id in ["street", "harbor"]:
		errands.fill()
	folk.fill()
	beasts.fill()
	_hatches()
	shelters.fill()

## The iron lids in the streets, and the ladders under them (turned2_hatches.gd): a way from anywhere to anywhere.
func _hatches() -> void:
	var id: String = world.area.id
	if not act.ways_open():
		return
	for h in Hatches.ALL:
		var q: Array = Hatches.ALL[h]
		if id == q[0]:
			_use("hatch:" + str(h), Vector3(q[1].x, world.area.ground(Vector3(q[1].x, 0, q[1].y)), q[1].y), "climb_down", 1.25, 0.35)
		elif id == "sewer":
			_use("hatch:" + str(h), Vector3(q[3].x + sin(q[4]) * 0.45, 0, q[3].y + cos(q[4]) * 0.45), "climb_up", 1.35, 1.5)

func _climb(h: String) -> void:
	TSfx.play(world, "unlock", -5.0, 0.7)
	TSfx.play(world, "creak", -12.0, 0.8)
	if world.area.id != "sewer" and not has("sewer_told"):      # the first time under the city
		world.engine.set_flag("sewer_told")
		_lines = [[Text.DIALOGUE["sV_7"], ""]]
		if world.engine.path == "embrace" and not dark():
			_lines.append([Text.DIALOGUE["sV_8"], ""])
	world._go_area(Hatches.ALL[h][0] if world.area.id == "sewer" else "sewer", "hatch_" + h, true)

## While the screen is still black, or at once on Resume: whoever stands on the market is there before she looks.
func arrive() -> void:
	folk.arrive()
	if world.area.id == "street" and not _todo.is_empty() and market_side(world.player.position):
		while not _todo.is_empty():
			_come(_todo.pop_front())
		_cull(true)

func ready() -> void:
	arrive()
	if world.area.id == "street" and market_side(world.player.position):
		world.hud.place("market")

## Somebody of the market takes their place.
func _come(q: Array) -> void:
	var w = world._someone(q[0], q[1], q[2], q[3])
	w.set_meta("when", q[4])
	if q.size() > 5:
		w.who.hair.set_shader_parameter("tone", q[5][0])
		w.who._root.scale *= q[5][1]
		Errands.dye(w, q[5])
	if w.path.size() > 1:                                       # (two on one round do not start together)
		w._target = randi() % w.path.size()
		var from: Vector3 = w.path[(w._target + w.path.size() - 1) % w.path.size()]
		w.put(from.lerp(w.path[w._target], randf() * 0.8), 0.0)
	match q[2]:
		"bench_man":
			w.who.propped = 0.34
			w.who.gasp = 0.4
			w.who.gasp_rate = 1.2
			w.who.nod = Vector3(0.55, 0.12, 0.30)
			w.who.nod_to = w.who.nod
		"reader":
			w.who.hold("hand_l", world.extras.thing("paper"))
			w.who.reach("hand_l", Vector3(0.10, 1.18, 0.34), 0.1)
		"paper_boy":
			w.who.hold("hand_l", world.extras.thing("paper"))
			w.who.reach("hand_l", Vector3(0.16, 1.18, 0.26), 0.1)
	_show(w, _on_duty(q[4]) and _seen_side(w.position))

func _on_duty(when: String) -> bool:
	match when:
		"day":
			return not dark()
		"night":
			return dark()
		"dealer":
			return quest("flour") in ["", "then"] or not dark()
		"thief":
			return dark() and quest("flour") == "go"
		"bench":
			return dark() and (quest("lamps") == "go" and not has("lamp_quay") or has("lamp_left"))
	return true

## Can one see this side of the bend from where the camera is?
func _seen_side(p: Vector3) -> bool:
	return Market.in_view("mk" if p.x < -12.0 else "st", world.rig.cam.position if world.rig != null else p) or p.x >= -12.0 and p.x < -2.0

func _show(w, on: bool) -> void:
	if w.visible == on:
		return
	w.visible = on
	w.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

## Whoever cannot be seen costs nothing: the other side of the bend, too far away, not their hour. Nobody comes or goes
## while she looks at the place, unless it takes too long.
func _cull(now: bool = false) -> void:
	if folk.on():
		return
	var far: float = [26.0, 42.0, 60.0, 60.0][world.level]
	for w in world._npcs:
		if not w.has_meta("when"):
			if w.id == "" or w.position.x > -2.0:
				_show(w, _seen_side(w.position))
			continue
		var d: float = w.position.distance_to(world.player.position)
		var near: bool = _seen_side(w.position) and d < (far if not w.visible else far + 4.0)
		var on := _on_duty(str(w.get_meta("when")))
		var was: bool = w.get_meta("duty", on)                  # (only the hour is waited for: whoever was out of sight is simply there)
		if near and on != was and d < 20.0 and not now and world.rig.cam.is_position_in_frustum(w.position + Vector3(0, 1, 0)):
			_wait[w] = float(_wait.get(w, 0.0)) + 0.25
			if _wait[w] < 9.0:
				_show(w, near and was)
				continue
		_wait.erase(w)
		w.set_meta("duty", on)
		_show(w, near and on and not (w.id in ["flowers", "grinder"] and (world.dlg.active and world.dlg.scene_id in ["p3_clock", "p3_accept"] or world.mode == "ending")))      # (nobody stands two steps off and listens)

# ---------------------------------------------------------------- the gate, the lamps, the clock

## Which of the single pieces are there now.
func shown() -> Dictionary:
	var on := open()
	var s := {"market_open": on, "market_shut": not on}
	var ways: bool = act.ways_open()
	for g in ["bridge", "gatehouse", "park_gate", "arches", "passage", "tower"]:
		s[g + "_open"] = ways
		s[g + "_shut"] = not ways
	for g in ["quay", "woods"]:
		s[g + "_open"] = act.link_open(g)
		s[g + "_shut"] = not act.link_open(g)
	for l in LAMPS:
		s[l] = has(l)
	s.merge(errands.shown())
	return s

## The lamps that were out and burn now (turned2_look.gd).
func light_lamps() -> void:
	var b := {}
	for l in LAMPS:
		if has(l):
			b[l] = true
	world.look.burning = b

## The hands of the tower clock: always four minutes fast.
func _clock() -> void:
	var m := fposmod(world.clock.hour * 60.0 + FAST, 720.0)
	for f in 4:
		var base := Basis(Vector3.UP, f * PI * 0.5)
		for q in [["clock_hour_%d", m / 720.0], ["clock_minute_%d", fposmod(m, 60.0) / 60.0]]:
			var h: Node3D = world.area.things.get(q[0] % f)
			if h != null:
				h.basis = base * Basis(Vector3(0, 0, 1), -TAU * float(q[1]))
	var hour := int(m / 60.0)
	if _bell_h >= 0 and hour != _bell_h and hour % 3 == 0 and world.mode == "play":
		TSfx.play(world, "bell_far", -9.0 if market_side(world.player.position) else -20.0)
	_bell_h = hour

func _light_lamp(id: String) -> void:
	world.engine.set_flag(id)
	light_lamps()
	act.things()
	TSfx.play(world, "burn", -10.0, 1.7)
	TSfx.play(world, "whoosh", -12.0, 1.5)

func _lamps_seen() -> bool:
	return has("lamp_shops") and has("lamp_cabs") and (has("lamp_quay") or has("lamp_left"))

# ---------------------------------------------------------------- what can be touched

func _use(id: String, at: Vector3, verb: String, r: float, up: float) -> void:
	at.y = world.area.ground(at) if world.area.low >= 0.0 else at.y
	world.area.extra.append({"id": id, "pos": at, "r": r, "verb": verb, "mark": at + Vector3(0, up, 0)})

func _letters() -> void:
	for l in LEAVES:
		var p: Vector3 = LEAF_AT[l]
		_use(l, Vector3(p.x, 0, p.z if l != "leaf_quay" else 41.2), "pick", 1.05, maxf(p.y, 0.05))
		if not has(l):
			var n: Node3D = world.extras.thing("music")
			n.position = Vector3(p.x, world.area.ground(p) + maxf(p.y, 0.02), p.z)
			n.rotation = Vector3(PI * 0.5, 0.2, 0) if l == "leaf_quay" else Vector3(0, 0.7 + p.x, 0)
			_lay_down(l, n, 0.10)
	for q in [["lamp_shops", Vector3(-28.4, 0, 15.9)], ["lamp_cabs", Vector3(-7.4, 0, 34.0)], ["lamp_quay", Vector3(-35.4, 0, 39.6)]]:
		_use(q[0], q[1], "light", 1.35, 2.1)
	_use("duke", DUKE_AT, "call", 2.3, 0.7)

## A thing to be found lies there, with a faint cold light over it.
func _lay_down(id: String, n: Node3D, up: float) -> void:
	var g := _mote(n.position + Vector3(0, up, 0))
	world.extras.put(n)
	world.extras.put(g)
	_nodes[id] = [n, g]

func _mote(at: Vector3) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.20, 0.20)
	g.mesh = q
	if _glint == null:
		_glint = ShaderMaterial.new()
		_glint.shader = Mats.shader(Extras.MOTE.replace("vec3(1.0, 0.72, 0.28)", "vec3(0.50, 0.66, 0.92)").replace("vec3(1.0, 0.93, 0.74)", "vec3(0.86, 0.93, 1.0)"))
		_glint.set_shader_parameter("k", 0.62)
	g.material_override = _glint
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = at
	return g

func _put_finds(id: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var f: Dictionary = FLOWERS.get(id, {})
	for k in f:
		var key := "flower:" + str(k)
		var turn := r.randf_range(-1.2, 1.2)
		if key in world.engine.found:
			continue
		var n: Node3D = _pressed(f[k][1], f[k][2], f[k][3])
		n.position = f[k][0] + Vector3(0, world.area.ground(f[k][0]) - f[k][0].y + 0.012, 0)
		n.rotation.y = turn
		_lay_down(key, n, 0.13)
		_use(key, f[k][0], "pick", 1.0, 0.05)
	var c: Dictionary = CUTTINGS.get(id, {})
	for k in c:
		var key := "cutting:" + str(k)
		var turn := r.randf_range(-1.2, 1.2)
		if key in world.engine.found:
			continue
		var n: Node3D = world.extras.thing("cutting")
		n.position = c[k] + Vector3(0, world.area.ground(c[k]) - c[k].y + 0.012, 0)
		n.rotation.y = turn
		_lay_down(key, n, 0.13)
		_use(key, c[k], "pick", 1.0, 0.05)
	var list: Array = CATS.get(id, [])
	var first: int = CAT_FROM.get(id, 0)
	for i in list.size():
		var key := "cat:%d" % (first + i)
		if key in world.engine.found and world.engine.path == "embrace":
			continue                                            # they have told each other
		_cats.append(_cat(key, list[i]))
		_use(key, list[i][0], "blink", 1.7, 0.45)

## Petals, how many, the middle: for the frame on her wall. (The boy keeps the daisy's place by the pump.)
static func look_of_flower(id: String) -> Array:
	for p in FLOWERS:
		if FLOWERS[p].has(id):
			return (FLOWERS[p][id] as Array).slice(1)
	return [Color(0.95, 0.94, 0.90), 12, Color(0.92, 0.74, 0.16)]

## A folded sheet of paper with a flower pressed in it.
func _pressed(petal: Color, count: int, middle: Color) -> Node3D:
	var x = world.extras
	var n := Node3D.new()
	var paper: StandardMaterial3D = x._mat(Color(0.86, 0.81, 0.68), 0.95)
	x._part(n, x._box(Vector3(0.115, 0.0014, 0.155)), paper, Vector3(-0.058, 0.006, 0), Vector3(0, 0, -0.10))
	x._part(n, x._box(Vector3(0.115, 0.0014, 0.155)), paper, Vector3(0.056, 0.013, 0), Vector3(0, 0, 0.24))
	var p: StandardMaterial3D = x._mat(petal, 0.9)
	for i in count:
		var a := TAU * i / count
		x._part(n, x._tube(0.013 if count < 9 else 0.008, 0.013 if count < 9 else 0.008, 0.0016), p, Vector3(-0.058 + cos(a) * 0.017, 0.0085, -0.022 + sin(a) * 0.017))
	x._part(n, x._tube(0.007, 0.007, 0.0024), x._mat(middle, 0.9), Vector3(-0.058, 0.009, -0.022))
	x._part(n, x._box(Vector3(0.0025, 0.001, 0.062)), x._mat(Color(0.24, 0.32, 0.17), 0.9), Vector3(-0.056, 0.008, 0.026), Vector3(0, 0.10, 0))
	x._part(n, x._box(Vector3(0.045, 0.0006, 0.004)), x._mat(Color(0.20, 0.12, 0.08), 0.9), Vector3(-0.058, 0.009, 0.066), Vector3(0, 0, -0.10))
	for c in n.get_children():
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

## 1 = she cannot touch it now, 0 = she can, -1 = none of mine.
func hidden(iid: String) -> int:
	var q: int = folk.hidden(iid)
	if q >= 0:
		return q
	q = errands.hidden(iid)
	if q >= 0:
		return q
	q = beasts.hidden(iid)
	if q >= 0:
		return q
	match iid:
		"market_gate":
			return 1 if open() else 0
		"bridge_gate", "gatehouse_gate", "arches_gate", "passage_gate", "tower_gate":
			return 1 if act.ways_open() else 0
		"quay_gate", "woods_gate":
			return 1 if act.link_open(iid.trim_suffix("_gate")) else 0
		"tower_door", "notice_board":
			return 0 if open() else 1
		"leaf_tower", "leaf_hall", "leaf_quay":
			return 0 if quest("organ") == "go" and not has(iid) else 1
		"lamp_shops", "lamp_cabs":
			return 0 if quest("lamps") == "go" and not has(iid) and dark() else 1
		"lamp_quay":
			return 0 if quest("lamps") == "go" and not has("lamp_quay") and not has("lamp_left") and dark() else 1
		"duke":
			return 0 if quest("duke") == "go" and open() else 1
	if iid.begins_with("flower:") or iid.begins_with("cutting:"):
		return 1 if iid in world.engine.found else 0
	if iid.begins_with("cat:"):
		for c in _cats:
			if c.id == iid:
				return 1 if c.run > 0.0 else 0
		return 1
	return -1

func interact(iid: String) -> bool:
	if folk.interact(iid) or beasts.interact(iid):
		return true
	if shelters.interact(iid):
		return true
	if iid.begins_with("hatch:"):
		_climb(iid.get_slice(":", 1))
		return true
	if errands.interact(iid):
		return true
	var e = world.engine
	match iid:
		"market_gate":
			TSfx.play(world, "locked", -8.0)
			_say_line("sY_21")
		"bridge_gate", "gatehouse_gate", "arches_gate", "passage_gate", "tower_gate":
			TSfx.play(world, "locked", -8.0)
			_say_line({"arches_gate": "sV_1", "passage_gate": "sV_2", "tower_gate": "sV_2"}.get(iid, "sH_16"))
		"quay_gate", "woods_gate":
			TSfx.play(world, "locked", -8.0)
			world.hud.say(Text.INNER[iid + ("_back" if world.area.id in ["harbor", "night_road"] and not (iid == "woods_gate" and world.area.id == "harbor") else "")])
		"cathedral_door", "archive_door", "bells_door", "station_door":
			TSfx.play(world, "locked", -8.0)
			_say_line({"cathedral_door": "sV_3", "archive_door": "sV_4", "bells_door": "sV_5", "station_door": "sV_6"}[iid])
		"notice_board":
			if quest("letters") == "":
				world.start_dialogue("q_letters")
			else:
				_say_line("sQ1_3" if quest("letters") == "go" else "sY_32")
		"tower_door":
			if quest("letters") == "go" and not has("l_tower"):
				world.start_dialogue("q_letter_tower")
			else:
				_say_line("sY_31")
		"leaf_tower", "leaf_hall", "leaf_quay":
			e.set_flag(iid)
			_take_away(iid)
			_say_line({"leaf_tower": "sQ4_4", "leaf_hall": "sQ4_5", "leaf_quay": "sQ4_6"}[iid])
			if has("leaf_tower") and has("leaf_hall") and has("leaf_quay"):
				moved("organ", "then")
			world.save_game()
		"lamp_shops", "lamp_cabs":
			_light_lamp(iid)
			_say_line("sQ2_4" if has("lamp_shops") and has("lamp_cabs") else "sQ2_3")
			_lamps_done()
			world.save_game()
		"lamp_quay":
			world.start_dialogue("q_lamp_quay")
		"duke":
			world.start_dialogue("q_duke_found")
		"bed":
			world.start_dialogue("bed")
		"cigar_door":
			if not has("part3"):
				return false
			TSfx.play(world, "locked", -8.0)
			_say_line("sY_34")
		_:
			if iid.begins_with("flower:") or iid.begins_with("cutting:"):
				_pick(iid)
				return true
			if iid.begins_with("cat:"):
				_meet(iid)
				return true
			return false
	return true

func _lamps_done() -> void:
	if quest("lamps") == "go" and _lamps_seen():
		moved("lamps", "then")

## An errand moves on.
func moved(id: String, at: String) -> void:
	if world.engine.set_quest(id, at):
		noted()

## Something new stands in the notebook.
func noted() -> void:
	world.hud.reveal("menu")
	world.hud.note_added()

func _say_line(id: String, who: String = "") -> void:
	_lines = []
	if who == "":
		world.hud.say(Text.DIALOGUE[id])
	else:
		world.hud.say(Text.DIALOGUE[id], "speech", Text.SPEAKERS.get(who, ""))

func _take_away(id: String) -> void:
	TSfx.play(world, "page", -4.0)
	if _nodes.has(id):
		for n in _nodes[id]:
			if is_instance_valid(n):
				n.queue_free()
		_nodes.erase(id)

# ---------------------------------------------------------------- what she finds

static func total(kind: String) -> int:
	return {"flower": Text.PRESSED.size(), "cutting": Text.CUTTINGS.size(), "cat": 10, "page": Text.PAGES.size(), "moth": Text.MOTHS.size(), "soldier": Text.SOLDIERS.size()}.get(kind, 0)

## Everything there is to find: 57.
static func all_finds() -> int:
	var n := 0
	for k in ["flower", "cutting", "cat", "page", "moth", "soldier"]:
		n += total(k)
	return n

## Kind of thing -> [what is written about each, her line at the first one, her line at the last one].
const KINDS := {"flower": [Text.PRESSED, "sF_0", ""], "cutting": [Text.CUTTINGS, "sN_0", "sN_9"], "page": [Text.PAGES, "sP_0", "sP_11"],
	"moth": [Text.MOTHS, "sM_0", "sM_9"], "soldier": [Text.SOLDIERS, "sS_0", "sS_10"]}

## Something that lay there: what it is, and how many of them she has.
func _pick(iid: String) -> void:
	var e = world.engine
	var kind := iid.get_slice(":", 0)
	if not e.add_found(iid):
		return
	_take_away(iid)
	noted()
	var it: Dictionary = KINDS[kind][0].get(iid.get_slice(":", 1), {})
	_lines = []
	if e.found_of(kind) == 1:
		_lines.append([Text.DIALOGUE[KINDS[kind][1]], ""])
	_lines.append(["%s (%d / %d). %s" % [world.tr(str(it.get("name", ""))), e.found_of(kind), total(kind), world.tr(str(it.get("text", "")))], ""])
	if KINDS[kind][2] != "" and e.found_of(kind) == total(kind):
		_lines.append([Text.DIALOGUE[KINDS[kind][2]], ""])
	world.hud.clear_caption()
	world.save_game()

## A slow blink at a cat.
func _meet(iid: String) -> void:
	var e = world.engine
	var cat := {}
	for c in _cats:
		if c.id == iid:
			cat = c
	if cat.is_empty():
		return
	var fresh: bool = e.add_found(iid)
	var bad: bool = e.path == "embrace"
	_lines = []
	if bad:
		_lines.append([Text.DIALOGUE["sK_4"], ""])
		TSfx.play(world, "hiss", -4.0)
		cat.run = 0.001
	else:
		cat.blink = 2.2
		var id := "sK_2"
		if not has("cat_met"):
			id = "sK_1"
		elif e.path == "fight" and not has("cat_warm"):
			id = "sK_3"
			e.set_flag("cat_warm")
		_lines.append([Text.DIALOGUE[id], ""])
		TSfx.play(world, "purr" if id == "sK_3" else "meow", -6.0, randf_range(0.92, 1.1))
	e.set_flag("cat_met")
	if fresh:
		noted()
		if e.found_of("cat") == total("cat"):
			_lines.append([Text.DIALOGUE["sK_5"], ""])
	world.hud.clear_caption()
	world.save_game()

# ---------------------------------------------------------------- the cats themselves

## What she reads with her new eyes: the name on the barge across the water, and the cat on the roof of its cabin.
func barge() -> void:
	var l := Label3D.new()
	l.text = "PATIENCE"
	l.font = world.hud.title_font()
	l.font_size = 96
	l.pixel_size = 0.0042
	l.modulate = Color(0.84, 0.74, 0.48)
	l.outline_size = 0
	l.shaded = true
	l.position = Vector3(-37.4, -0.74, 46.035)      # on the flat side of the hull, above the mist
	l.rotation.y = PI + 0.02
	world.extras.put(l)
	var c: Dictionary = _cat("", [Vector3(-42.6, 0.0, 47.2), PI + 0.5, Color(0.16, 0.12, 0.10)])
	(c.node as Node3D).position = Vector3(-42.6, 0.755, 47.2)

## A cat that sits: a few round pieces, two eyes that catch the light, a tail that lies round its feet.
func _cat(id: String, q: Array) -> Dictionary:
	var x = world.extras
	var n := Node3D.new()
	var at: Vector3 = q[0]
	at.y = world.area.ground(at)
	n.position = at
	n.rotation.y = q[1]
	var fur: StandardMaterial3D = x._mat(q[2], 0.92)
	fur.rim_enabled = true
	fur.rim = 0.45
	fur.rim_tint = 0.5
	var pale: StandardMaterial3D = x._mat((q[2] as Color).lerp(Color(0.8, 0.76, 0.70), 0.45), 0.92)
	var ball := SphereMesh.new()
	ball.radial_segments = 14
	ball.rings = 8
	var put := func(m: Mesh, mat: Material, p: Vector3, s: Vector3, turn: Vector3) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.transform = Transform3D(Basis.from_euler(turn) * Basis.from_scale(s), p)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if world.level == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		n.add_child(mi)
		return mi
	# (a ball is 1 m across)
	put.call(ball, fur, Vector3(0, 0.105, -0.055), Vector3(0.175, 0.205, 0.215), Vector3(0.10, 0, 0))
	put.call(ball, fur, Vector3(0, 0.185, 0.005), Vector3(0.135, 0.230, 0.150), Vector3(-0.28, 0, 0))
	put.call(ball, pale, Vector3(0, 0.200, 0.048), Vector3(0.080, 0.130, 0.060), Vector3(-0.15, 0, 0))
	for s in [-1.0, 1.0]:
		put.call(ball, fur, Vector3(s * 0.075, 0.060, -0.030), Vector3(0.075, 0.115, 0.165), Vector3(0, 0, 0))
		put.call(ball, fur, Vector3(s * 0.031, 0.080, 0.062), Vector3(0.042, 0.185, 0.046), Vector3(-0.05, 0, 0))
		put.call(ball, pale, Vector3(s * 0.031, 0.014, 0.078), Vector3(0.044, 0.028, 0.062), Vector3.ZERO)
	var head := Node3D.new()
	head.position = Vector3(0, 0.318, 0.040)
	n.add_child(head)
	var on_head := func(m: Mesh, mat: Material, p: Vector3, s: Vector3, turn: Vector3) -> MeshInstance3D:
		var mi: MeshInstance3D = put.call(m, mat, p, s, turn)
		n.remove_child(mi)
		head.add_child(mi)
		return mi
	on_head.call(ball, fur, Vector3.ZERO, Vector3(0.112, 0.098, 0.106), Vector3.ZERO)
	on_head.call(ball, pale, Vector3(0, -0.020, 0.043), Vector3(0.052, 0.036, 0.040), Vector3.ZERO)
	on_head.call(ball, x._mat(Color(0.45, 0.22, 0.20), 0.6), Vector3(0, -0.009, 0.063), Vector3(0.012, 0.008, 0.008), Vector3.ZERO)
	var ear: CylinderMesh = x._tube(0.5, 0.02, 1.0)             # (its narrow end up)
	var eyes: Array = []
	var glow: StandardMaterial3D = x._mat(Color(0.62, 0.66, 0.16), 0.15)
	glow.emission_enabled = true
	glow.emission = Color(0.50, 0.62, 0.12)
	glow.emission_energy_multiplier = 0.55
	for s in [-1.0, 1.0]:
		on_head.call(ear, fur, Vector3(s * 0.034, 0.056, -0.004), Vector3(0.044, 0.056, 0.024), Vector3(0.0, 0, -s * 0.24))
		eyes.append(on_head.call(ball, glow, Vector3(s * 0.023, 0.008, 0.0465), Vector3(0.019, 0.019, 0.010), Vector3(0, s * 0.35, 0)))
		on_head.call(ball, x._mat(Color(0.01, 0.01, 0.01), 0.1), Vector3(s * 0.0237, 0.008, 0.0505), Vector3(0.0055, 0.0155, 0.006), Vector3(0, s * 0.35, 0))
	var tail := Node3D.new()                                    # round to its left foot
	n.add_child(tail)
	tail.position = Vector3(0, 0.030, -0.145)
	for i in 11:
		var u := i / 10.0
		var a := -0.5 + u * 2.5
		var mi: MeshInstance3D = put.call(ball, fur, Vector3(0.13 * sin(a) + 0.02, 0.0 + 0.012 * sin(u * PI), 0.13 - 0.13 * cos(a) - 0.02), Vector3.ONE * lerpf(0.048, 0.036, u), Vector3.ZERO)
		n.remove_child(mi)
		tail.add_child(mi)
	x.put(n)
	return {"id": id, "node": n, "head": head, "eyes": eyes, "tail": tail, "blink": 0.0, "next": randf_range(1.0, 5.0), "run": 0.0, "yaw": float(q[1]), "say": randf_range(8.0, 25.0)}

func _tick_cats(dt: float) -> void:
	var her: Vector3 = world.player.position
	for c in _cats:
		var n: Node3D = c.node
		if not is_instance_valid(n):
			continue
		var d: float = n.position.distance_to(her)
		n.visible = d < 34.0 and _seen_side(n.position) and c.run < 1.4
		if not n.visible:
			continue
		if c.run > 0.0:                                          # low and fast, along the wall and away
			c.run += dt
			var away: Vector3 = n.position - her
			away.y = 0.0
			away = away.normalized()
			n.rotation.y = lerp_angle(n.rotation.y, atan2(away.x, away.z), 1.0 - exp(-14.0 * dt))
			n.scale = Vector3(1.12, 0.74, 1.35)
			n.position += Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * 6.5 * dt
			n.position.y = world.area.ground(n.position) + absf(sin(c.run * 22.0)) * 0.05
			if c.run >= 1.4 or not world.area.bounds.has_point(n.position + Vector3(0, 0.6, 0)):
				c.run = 1.4
				n.visible = false
			continue
		c.next -= dt
		if c.next <= 0.0:
			c.next = randf_range(2.5, 7.0)
			c.blink = maxf(c.blink, 0.18)
		c.blink = maxf(0.0, c.blink - dt)
		var lid := 1.0
		if c.blink > 0.0:
			lid = 0.12 if c.blink < 0.2 else 1.0 - 0.88 * sin(clampf((2.2 - c.blink) / 2.0, 0.0, 1.0) * PI)
		for e in c.eyes:
			e.scale.y = 0.019 * lid
		(c.tail as Node3D).rotation.y = 0.05 * sin(world._t * 1.3 + c.yaw * 5.0)
		# it looks at whoever comes near; at her most of all
		var to: Vector3 = n.global_transform.affine_inverse() * (her + Vector3(0, 1.4, 0))
		var yaw := clampf(atan2(to.x, to.z), -1.1, 1.1) if d < 6.0 else 0.35 * sin(world._t * 0.3 + c.yaw)
		var pitch := clampf(-atan2(to.y - 0.3, Vector2(to.x, to.z).length()), -0.6, 0.2) if d < 6.0 else 0.0
		(c.head as Node3D).rotation = (c.head as Node3D).rotation.lerp(Vector3(pitch, yaw, 0), 1.0 - exp(-4.0 * dt))
		c.say -= dt
		if c.say <= 0.0 and d < 7.0:
			c.say = randf_range(20.0, 45.0)
			if world.engine.path != "embrace":
				TSfx.play(world, "meow", -16.0, randf_range(0.9, 1.15))

# ---------------------------------------------------------------- Duke

func _put_duke() -> void:
	var at := DUKE_AT
	match quest("duke"):
		"then":
			at = Vector3.INF
		"done":
			at = DUKE_HOME
	world.extras._beast("Husky", 0.74, DUKE_AT if at == Vector3.INF else at, 0.5, PackedVector3Array())
	if world.extras._beasts.is_empty():
		return
	_duke = world.extras._beasts.pop_back()
	_duke["follow"] = quest("duke") == "then"
	_duke["there"] = at != Vector3.INF

## The grey dog of the square is Duke: he is not there while he is lost or at home.
func duke_away() -> bool:
	return open() or quest("duke") == "done"

## Is this place in the picture at all: on her side of the bend, and not too far off?
func seen_from_here(p: Vector3, far: float) -> bool:
	return p.distance_to(world.player.position) < far and (world.area.id != "street" or _seen_side(p))

func duke_near() -> bool:
	return not _duke.is_empty() and _duke.follow and (_duke.node as Node3D).position.distance_to(world.player.position) < 9.0

func _tick_duke(dt: float) -> void:
	if _duke.is_empty() or not is_instance_valid(_duke.node):
		return
	var n: Node3D = _duke.node
	var her: Vector3 = world.player.position
	if not _duke.there:                                         # he has waited for her at the door
		_duke.there = true
		n.position = world._beside(1.6)
		n.position.y = world.area.ground(n.position)
		_trail = [her]
	if not _duke.follow:
		n.visible = _seen_side(n.position) and n.position.distance_to(her) < 45.0 and (quest("duke") != "done" or not folk.on() or folk.at_post("boy"))      # (he goes home with the boy)
		if n.position.distance_to(her) < 5.0 and quest("duke") != "done":
			_turn_beast(her - n.position, dt)
		return
	n.visible = true
	if _trail.is_empty() or world._flat(her - _trail.back()) > 0.3:
		_trail.append(her)
	var far: float = world._flat(her - n.position)
	while _trail.size() > 1 and world._flat(_trail[0] - n.position) < 0.35:
		_trail.pop_front()
	if far < 1.7 or world.mode in ["dialogue", "ending"]:
		world.extras._beast_clip(_duke, "Idle")
		if far < 3.0:
			_turn_beast(her - n.position, dt)
			while _trail.size() > 2:
				_trail.pop_front()
		return
	if far > 24.0:                                              # (lost his way: he is simply there again)
		n.position = world._beside(2.2)
		_trail = [her]
		return
	var v := 1.5 if far < 2.8 else (3.2 if far < 5.0 else 5.4)
	var d: Vector3 = _trail[0] - n.position
	_turn_beast(d, dt * 2.0)
	d.y = 0.0
	n.position += d.normalized() * minf(v * dt, d.length())
	n.position.y = lerpf(n.position.y, world.area.ground(n.position), 1.0 - exp(-12.0 * dt))
	world.extras._beast_clip(_duke, "Walk" if v < 3.0 else "Gallop")
	if _duke.ap != null:
		_duke.ap.speed_scale = 1.5 if v < 3.0 else (0.75 if v < 4.0 else 1.0)

func _turn_beast(d: Vector3, dt: float) -> void:
	if Vector2(d.x, d.z).length() < 0.05:
		return
	_duke.yaw = lerp_angle(_duke.yaw, atan2(d.x, d.z), 1.0 - exp(-5.0 * dt))
	(_duke.node as Node3D).rotation.y = _duke.yaw

# ---------------------------------------------------------------- the pigeons

func _put_birds() -> void:
	var x = world.extras
	var greys := [Color(0.34, 0.36, 0.41), Color(0.26, 0.27, 0.31), Color(0.46, 0.43, 0.42)]
	for i in ([4, 9, 9, 9][world.level]):
		var n := Node3D.new()
		var m: StandardMaterial3D = x._mat(greys[i % 3], 0.7)
		var neck: StandardMaterial3D = x._mat(Color(0.14, 0.26, 0.24), 0.35, 0.4)
		var ball := SphereMesh.new()
		ball.radial_segments = 10
		ball.rings = 6
		for q in [[m, Vector3(0, 0.095, 0), Vector3(0.10, 0.10, 0.19), -0.25], [neck, Vector3(0, 0.150, 0.075), Vector3(0.058, 0.095, 0.060), 0.25],
				[m, Vector3(0, 0.200, 0.092), Vector3(0.050, 0.048, 0.056), 0.0], [m, Vector3(0, 0.085, -0.125), Vector3(0.060, 0.018, 0.12), -0.1]]:
			var mi := MeshInstance3D.new()
			mi.mesh = ball
			mi.material_override = q[0]
			mi.transform = Transform3D(Basis(Vector3.RIGHT, q[3]) * Basis.from_scale(q[2]), q[1])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
		var wings: Array = []
		for s in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(s * 0.045, 0.125, 0.01)
			var mi := MeshInstance3D.new()
			mi.mesh = ball
			mi.material_override = m
			mi.transform = Transform3D(Basis.from_scale(Vector3(0.21, 0.012, 0.13)), Vector3(s * 0.10, 0, -0.02))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.add_child(mi)
			w.visible = false
			n.add_child(w)
			wings.append(w)
		x.put(n)
		n.position = PIGEONS[i]
		n.rotation.y = randf() * TAU
		_birds.append({"node": n, "home": PIGEONS[i], "wings": wings, "fly": -1.0, "to": Vector3.ZERO, "away": 0.0, "t": randf() * 9.0})

func _tick_birds(dt: float) -> void:
	var here := market_side(world.player.position) and not dark()
	var her: Vector3 = world.player.position
	var up := false
	for b in _birds:
		var n: Node3D = b.node
		if b.away > 0.0:                                        # on the roof of the hall
			b.away -= dt
			n.visible = false
			if b.away <= 0.0 and (her.distance_to(b.home) < 10.0 or not here):
				b.away = 6.0
			elif b.away <= 0.0:
				n.position = b.home
				b.fly = -1.0
			continue
		n.visible = here
		if not here:
			continue
		if b.fly >= 0.0:
			b.fly += dt
			n.position += b.to * dt * minf(1.0, 0.35 + b.fly)
			n.rotation.y = atan2(b.to.x, b.to.z)
			for i in 2:
				b.wings[i].visible = true
				b.wings[i].rotation.z = (1.0 if i == 1 else -1.0) * (0.15 + 0.95 * sin(world._t * 34.0 + b.t))
			if b.fly > 3.0:
				b.away = randf_range(16.0, 40.0)
			continue
		for w in b.wings:
			w.visible = false
		b.t += dt
		var beat := fmod(b.t, 3.4)
		n.rotation.x = 0.75 * maxf(0.0, sin(beat * 9.0)) if beat < 1.4 else 0.0
		if beat > 2.6:                                          # a few steps
			n.position += Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * 0.22 * dt
			if n.position.distance_to(b.home) > 1.3:
				var h: Vector3 = b.home - n.position
				n.rotation.y = atan2(h.x, h.z)
		elif beat - dt < 2.0 and beat >= 2.0:
			n.rotation.y += randf_range(-1.0, 1.0)
		if n.position.distance_to(her) < (3.4 if world.player.speed > 2.2 else 1.7):
			var a: Vector3 = n.position - her
			a.y = 0.0
			b.to = (a.normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6)) * 3.4 + Vector3(0, randf_range(2.4, 3.4), 0))
			b.fly = 0.0
			up = true
	if up:
		TSfx.play(world, "wings", -5.0, randf_range(0.9, 1.1))

# ---------------------------------------------------------------- the organ

## Which tune she plays: with holes in it until somebody finds the leaves.
func _tune() -> String:
	if quest("organ") != "done":
		return "organ_broken"
	return "organ_lullaby" if has("tune_lullaby") else "organ_waves"

func _tick_organ(dt: float) -> void:
	var g: Vector3 = world.area.spots["grinder"][0]
	var d: float = g.distance_to(world.player.position)
	var near: bool = d < 26.0 and market_side(world.player.position) and (not folk.on() or folk.at_post("grinder"))
	if near and (_organ == null or not is_instance_valid(_organ) or _organ_id != _tune()):
		if _organ != null and is_instance_valid(_organ):
			_organ.queue_free()
		_organ_id = _tune()
		_organ = TSfx.loop(world.extras._here, _organ_id, -60.0)
	if _organ == null or not is_instance_valid(_organ) or not _organ.playing:
		return
	var base := 0.0
	var settings = world.get_node_or_null("/root/Settings")
	if settings != null and settings.has_method("group_db"):
		var x = settings.group_db("game")
		base = float(x) if x != null else -60.0
	var talk: bool = world.mode == "dialogue" and not world.dlg.scene_id == "q_organ_back"
	var want := base - 13.0 - d * 0.95 - (7.0 if talk else 0.0) if near else -60.0
	_organ.volume_db = move_toward(_organ.volume_db, want, dt * 40.0)
	if not near and _organ.volume_db <= -59.0:
		_organ.queue_free()
		_organ = null
	var w = world.speaker("grinder")
	if w != null and w.visible and d < 18.0 and w._talk <= 0.0 and not world.mode == "dialogue":     # his hand on the crank
		var a: float = world._t * (5.2 if _organ_id != "organ_lullaby" else 3.6)
		w.who.reach("hand_r", Vector3(-0.24, 1.02 + 0.085 * sin(a), 0.40 + 0.085 * cos(a)), 0.12)

# ---------------------------------------------------------------- talking

func talk(n) -> bool:
	if folk.talk(n) or errands.talk(n):
		return true
	var go: String = quest("letters")
	match n.id:
		"grinder":
			if go == "go" and not has("l_grinder"):
				return world.start_dialogue("q_letter_grinder")
			if quest("organ") == "":
				return world.start_dialogue("q_organ")
			if quest("organ") == "then":
				return world.start_dialogue("q_organ_back")
			return _word(n, "grinder")
		"flowers":
			if go == "go" and not has("l_flowers"):
				return world.start_dialogue("q_letter_flowers")
			if world.engine.found_of("flower") >= total("flower") and not has("flowers_told"):
				return world.start_dialogue("q_flowers_all")
			return _word(n, "flowers")
		"lamplighter":
			if not n.has_meta("when") or not open():
				return false
			if n.get_meta("when") == "day":
				if has("lamp_talked") and quest("lamps") == "":
					return _word(n, "lamplighter_day", "lamplighter")
				world.engine.set_flag("lamp_talked")
				return false
			if quest("lamps") == "":
				return world.start_dialogue("q_lamps")
			if quest("lamps") == "then":
				return world.start_dialogue("q_lamps_back")
			return _word(n, "lamplighter_market", "lamplighter")
		"boy":
			if quest("duke") == "":
				return world.start_dialogue("q_duke")
			if quest("duke") == "then" and duke_near():
				return world.start_dialogue("q_duke_home")
			if quest("duke") == "done":
				return _word(n, "boy")
			n.talk_to(world.player.position)
			_say_line("sQ3_3", "boy")
			return true
		"dealer":
			if quest("flour") == "":
				return world.start_dialogue("q_flour")
			if quest("flour") == "then":
				return world.start_dialogue("q_flour_dealer")
			return _word(n, "dealer")
		"thief":
			return world.start_dialogue("q_flour_boy")
		"cabman":
			if not has("part3_over"):
				n.talk_to(world.player.position)
				_say_line("sC_1", "cabman")
				return true
			if world.area.id == "harbor":
				world.engine.set_flag("at_harbor")
			else:
				world.engine.clear_flag("at_harbor")
			return world.start_dialogue("cab")
		"bench_man", "mk_baker", "mk_books", "paper_boy", "reader":
			return _word(n, n.id)
	return false

func _word(n, key: String, name: String = "") -> bool:
	n.talk_to(world.player.position)
	_lines = []
	world.hud.say(Text.NPC_LINES[key]["all"], "speech", Text.SPEAKERS[key if name == "" else name])
	return true

func mute(n) -> bool:
	return not n.visible

# ---------------------------------------------------------------- the scenes of the errands

## Her place in front of somebody, a step away.
func _before(w, m: float = 1.25) -> void:
	if w == null:
		return
	w.rotation.y = w._home
	w.yaw = w._home
	var to: Vector3 = w.position + w.ahead() * m
	if world.area.is_free(to, 0.25):
		to.y = world.area.ground(to)
		world.player.put(to, w._home + PI)

func before_scene(id: String) -> void:
	folk.cast(id)
	errands.before_scene(id)
	match id:
		"q_flour_boy":
			_before(world.speaker("thief"), 1.1)
		"q_duke_found":
			if not _duke.is_empty():                              # a step and a half from him, wherever she came from
				var d: Vector3 = (_duke.node as Node3D).position
				var from: Vector3 = world.player.position - d
				var a := atan2(from.x, from.z) if Vector2(from.x, from.z).length() > 0.3 else 0.4
				for i in 16:
					var turn := a + (i % 2 * 2 - 1) * ceilf(i / 2.0) * PI / 8.0
					var q := d + Vector3(sin(turn), 0, cos(turn)) * 1.6
					if world.area.is_free(q, 0.27):
						q.y = world.area.ground(q)
						world.player.put(q, turn + PI)
						break
				world.player.face(d)

func after_scene(id: String) -> void:
	folk.scene_over()
	errands.after_scene(id)
	match id:
		"q_letters", "q_letter_grinder", "q_letter_flowers", "q_letter_tower":
			if quest("letters") == "go" and has("l_grinder") and has("l_flowers") and has("l_tower"):
				moved("letters", "done")
				_lines.append([Text.DIALOGUE["sQ1_19"], ""])
		"q_lamp_quay":
			_lamps_done()
			var m = world.speaker("bench_man")
			if m != null and has("lamp_left"):
				m.quiet()
		"q_flour_boy", "q_flour_dealer":
			for w in world._npcs:
				if w.id == "thief" and quest("flour") != "go":
					w.set_meta("when", "never")
		"q_duke_found":
			_duke["follow"] = true
			_trail = [world.player.position]
			_lines.append([Text.DIALOGUE["sY_40"], ""])
		"cab", "bed":
			return
	if id.begins_with("q_"):
		world.save_game()

## A `stage:` event of the errands. True: it was one of mine.
func stage(n: String, now: bool) -> bool:
	if errands.stage(n, now):
		return true
	match n:
		"quay_lit":
			_light_lamp("lamp_quay")
		"bench_goes":
			var m = world.speaker("bench_man")
			if m != null and folk.on():
				if now:
					_show(m, false)                          # (he walks to the bench under the next lamp by himself)
			elif m != null:
				m.seated = false
				m.who.propped = 0.0
				m.who.gasp = 0.0
				m.who.nod_to = Vector3.ZERO
				m.set_meta("when", "never")
				m.who.idle_clip = "Idle_Loop"
				if now:
					_show(m, false)
				else:
					m.put(m.position + Vector3(0, 0, -0.75), PI)
					m.goes = true
					m.path = PackedVector3Array([m.position, Vector3(-46.0, 0, 38.6)])
					m._target = 1
					m._wait = 0.0
		"duke_leans", "duke_stares":
			pass
		"duke_comes":
			if not _duke.is_empty():
				var p = world.player
				var to: Vector3 = p.position + p.ahead() * 0.75
				to.y = world.area.ground(to)
				var d: Node3D = _duke.node
				if now:
					d.position = to
				else:
					world.extras._beast_clip(_duke, "Walk")
					var tw := d.create_tween()
					tw.tween_property(d, "position", to, clampf(d.position.distance_to(to) / 1.1, 0.2, 2.4))
					tw.tween_callback(world.extras._beast_clip.bind(_duke, "Idle"))
		"duke_home":
			if not _duke.is_empty():
				_duke.follow = false
				if not now:
					TSfx.play(world, "bark", -8.0, 1.15)
		"organ_plays":
			world.engine.set_quest("organ", "done")
		"thief_goes":
			var t = world.speaker("thief")
			if t != null and folk.on():
				folk._pinned.erase("thief")                  # home, by himself
			elif t != null:
				t.set_meta("when", "never")
				if now:
					_show(t, false)
				else:
					t.goes = true
					t.path = PackedVector3Array([t.position, Vector3(-7.2, 0, 17.6), Vector3(-9.8, 0, 13.0)])
					t._target = 1
					t._wait = 0.0
		"ring_dealer":
			var w = folk.fetch("dealer") if folk.on() else world.speaker("dealer")
			if w == null:
				return true
			_show(w, true)
			w.rotation.y = w._home
			w.yaw = w._home
			var f: Vector3 = w.ahead()
			var side := f.cross(Vector3.UP)
			world.player.put(w.position + f * 1.45 + side * 0.35, w._home + PI)
			var t = world.speaker("thief")
			if t != null:
				t.put(w.position + f * 1.15 - side * 0.55, w._home + PI)
			if not now:
				TSfx.play(world, "unlock", -6.0, 1.5)
				act.blink()
		"rested":
			shelters.lie_down()
		"slept":
			world.engine.set_flag("slept_once")
		_:
			return false
	return true

# ---------------------------------------------------------------- the errands on the compass

## Every errand that is on, as a list of places: [place, Vector3]. all = also what has to wait for another hour (the map shows it).
func groups(all: bool) -> Array:
	var by: Array = []
	var night := all or dark()
	var w: Dictionary = Finds.WHERE
	var left := func(q: Array) -> Array:                       # what of it is still to be done
		return q.filter(func(p): return not has(p[0])).map(func(p): return p[1])
	if quest("letters") == "go":
		by.append(left.call([["l_grinder", w.grinder], ["l_flowers", w.flowers], ["l_tower", w.tower_door]]))
	if quest("lamps") == "go":
		by.append(left.call([["lamp_shops", w.lamp_shops], ["lamp_cabs", w.lamp_cabs], ["lamp_left" if has("lamp_left") else "lamp_quay", w.lamp_quay]]) if night else [])
	elif quest("lamps") == "then" and night:
		by.append([w.mk_lamplighter])
	if quest("duke") == "go":
		by.append([["street", DUKE_AT]])
	elif quest("duke") == "then":
		by.append([w.by_pump])
	if quest("organ") == "go":
		by.append(left.call([["leaf_tower", ["street", LEAF_AT.leaf_tower]], ["leaf_hall", ["street", LEAF_AT.leaf_hall]], ["leaf_quay", ["street", LEAF_AT.leaf_quay]]]))
	elif quest("organ") == "then":
		by.append([w.grinder])
	if quest("flour") == "go" and night:
		by.append([w.flour_boy])
	elif quest("flour") == "then":
		by.append([w.grain_dealer])
	if world.engine.found_of("flower") >= total("flower") and not has("flowers_told"):
		by.append([w.flowers])
	by.append_array(errands.groups(all))
	return by

## Who would have something for her, and is there now: [place, Vector3].
func asks() -> Array:
	var who: Array = []
	for q in [["letters", "notice_board"], ["organ", "grinder"], ["lamps", "mk_lamplighter"], ["duke", "by_pump"], ["flour", "grain_dealer"]]:
		if quest(q[0]) == "" and (q[0] != "lamps" or dark()):
			who.append(Finds.WHERE[q[1]])
	return (who + errands.asks()).filter(there)

## Whose place it is (turned2_finds.gd WHERE -> turned2_folk_data.gd PEOPLE). They have hours now.
const WHOSE := {"grinder": "grinder", "flowers": "flowers", "mk_lamplighter": "lamplighter", "by_pump": "boy", "grain_dealer": "dealer", "toymaker": "toymaker",
	"photographer": "photographer", "manager": "manager", "mourner": "mourner", "watchman": "watchman", "crate_man": "crate_man"}

## Is he there now, whom she needs at this place? (Places without anybody: always.)
func there(p: Array) -> bool:
	if not folk.on():
		return true
	for k in WHOSE:
		if Finds.WHERE[k] == p:
			return folk.at_post(WHOSE[k])
	return true

## Whom an errand needs next, and when they are there today, for the notebook: [[who, from, to], ...]
const NEEDS := {"letters:go": ["grinder", "flowers"], "lamps:then": ["lamplighter"], "duke:then": ["boy"], "organ:then": ["grinder"], "flour:then": ["dealer"], "soldiers:then": ["toymaker"],
	"plates:then": ["photographer"], "prompter:go": ["manager"], "moths:then": ["watchman"]}
func hours_of(errand: String) -> Array:
	var out: Array = []
	if folk.on():
		for pid in NEEDS.get(errand, []):
			if errand == "letters:go" and has({"grinder": "l_grinder", "flowers": "l_flowers"}[pid]):
				continue
			for st in Folk.stops(pid, world.clock.day):
				if (st[2] as String).begins_with("@"):
					out.append([Folk.id_of(pid), fmod(st[0], 24.0), fmod(st[1], 24.0)])
	return out

## The nearest place of every errand that is on, here where she is (the silver marks).
func points() -> Array:
	var here: String = world.area.id
	if not here in Folk.OUTDOOR or not open():
		return []
	var by := groups(false)
	if quest("letters") == "" and world.engine.quests.is_empty() and act.roams() and world.engine.mission == "" or by.all(func(q): return q.is_empty()) and act.roams() and world.engine.mission == "":
		by.append(asks())                                       # nothing begun and no story in hand: the nearest one who has something for her
	var her: Vector3 = world.player.position
	var out: Array = []
	for q in by:
		var best := Vector3.INF
		var far := INF
		for p in q:
			var over: bool = (p[0] == "harbor" and here in Folk.Tunnels.JOINED or here == "harbor" and p[0] in Folk.Tunnels.JOINED) and act.link_open("quay")      # by way of the covered way to the harbor
			if not there(p) or p[0] != here and not over and not (p[0] in Folk.Tunnels.JOINED and here in Folk.Tunnels.JOINED):
				continue
			var at: Vector3 = p[1]
			var d := her.distance_to(at)
			if over:
				var mid: Vector3 = Folk.Tunnels.middle(Folk.Tunnels.QUAY)
				var mid_st: Vector3 = mid + Folk.Tunnels.QUAY.shift
				if here == "harbor":
					d = her.distance_to(mid) + float(Folk.Tunnels.toward(mid_st, "street", p[0], p[1])[0])
					at = mid
				else:
					var t: Array = Folk.Tunnels.toward(her, here, "street", mid_st)
					d = float(t[0]) + mid.distance_to(p[1])
					at = t[1]
			elif p[0] != here:                                   # in another quarter: the covered way that makes it shortest
				var w: Array = Folk.Tunnels.toward(her, here, p[0], p[1])
				d = w[0]
				at = w[1]
			if d < far:
				far = d
				best = at
		if best != Vector3.INF and not best in out:
			out.append(best)
	return out

# ---------------------------------------------------------------- what the map in the notebook asks (turned2_map.gd)

## Which quarter a point of a place belongs to.
static func quarter(place: String, p: Vector2) -> String:
	if place != "street":
		return place
	if p.x < -8.0 and p.y > 5.3 or p.x < -12.5:
		return "market"
	if Rect2(30.0, 7.4, 21.0, 36.0).has_point(p):
		return "park"
	if Rect2(108.2, -21.5, 18.0, 9.2).has_point(p):
		return "yard"
	return "street"

## [place, Vector2, true = an errand goes on there, false = somebody there has one for her, is it any use now (they have hours)]
func on_map() -> Array:
	var out: Array = []
	if not open():
		return out
	var seen := {}
	for g in groups(true):
		for p in g:
			seen[Vector2(p[1].x, p[1].z)] = true
			out.append([p[0], Vector2(p[1].x, p[1].z), true, there(p)])
	for p in asks():
		if not seen.has(Vector2(p[1].x, p[1].z)):
			out.append([p[0], Vector2(p[1].x, p[1].z), false, true])
	return out

## Does she know that there is something to find?
func finds_out() -> bool:
	return not world.engine.found.is_empty() or not world.engine.quests.is_empty()

static var _lie := {}                   # find -> its quarter
static func lie() -> Dictionary:
	if _lie.is_empty():
		for f in [["flower", FLOWERS], ["cutting", CUTTINGS]]:
			for place in f[1]:
				for k in f[1][place]:
					var q = f[1][place][k]
					var at: Vector3 = q if q is Vector3 else q[0]
					_lie["%s:%s" % [f[0], k]] = quarter(place, Vector2(at.x, at.z))
		_lie["flower:daisy"] = "market"
		for place in CATS:
			for i in (CATS[place] as Array).size():
				_lie["cat:%d" % (int(CAT_FROM[place]) + i)] = quarter(place, Vector2(CATS[place][i][0].x, CATS[place][i][0].z))
		for f in [["page", Finds.PAGES], ["moth", Finds.MOTHS], ["soldier", Finds.SOLDIERS]]:
			for k in f[1]:
				_lie["%s:%s" % [f[0], k]] = quarter(f[1][k][0], Vector2(f[1][k][1].x, f[1][k][1].z))
		_lie["page:last"] = "market"
	return _lie

## How many things she has found in a quarter, and how many there are.
func found_in(q: String) -> Vector2i:
	var n := Vector2i.ZERO
	var l := lie()
	for f in l:
		if l[f] == q:
			n.y += 1
			if f in world.engine.found:
				n.x += 1
	return n

# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	if world.area == null:
		return
	world.clock.day_s = 24.0 * Folk.HOUR if folk.on() else 0.0
	folk.tick(dt)
	bite.tick(dt)
	shelters.tick(dt)
	marks.tick(dt)
	beasts.tick(dt)
	errands.tick(dt)
	_been -= dt
	if _been <= 0.0 and world.player != null and world.mode in ["play", "dialogue"]:
		_been = 0.5
		var here: String = world.area.id
		if here in Folk.OUTDOOR:
			here = quarter(here, Vector2(world.player.position.x, world.player.position.z))
		if not has("been_" + here):
			world.engine.set_flag("been_" + here)
	if world.mode in ["play", "still"] and not _lines.is_empty() and not world.hud.caption_busy() and act._say.is_empty():
		var q: Array = _lines.pop_front()
		world.hud.say(q[0], "inner", "", maxf(3.4, float(world.tr(q[0]).length()) * 0.058))
	if not world.area.id in Folk.OUTDOOR:
		return
	if _glint != null:
		_glint.set_shader_parameter("clock", fmod(world._t, 628.0))
	_tick_cats(dt)
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		var her: Vector3 = world.player.position
		for id in _nodes:
			var far: float = (_nodes[id][0] as Node3D).position.distance_to(her)
			var on: bool = far < 26.0 and (not id in LEAVES or quest("organ") == "go")
			_nodes[id][0].visible = on
			_nodes[id][1].visible = on and far < 15.0
		if world.area.id == "street":
			_clock()
			if open():
				_cull()
				if market_side(her) and world.mode == "play":
					world.hud.place("market")
					if quest("letters") == "" and not has("market_seen"):
						world.engine.set_flag("market_seen")
	if world.area.id != "street" or not open():
		return
	_tick_todo(dt)
	_tick_duke(dt)
	_tick_birds(dt)
	_tick_organ(dt)

## The people of the market come one by one while she walks through the passage: all at once would stop the picture.
func _tick_todo(dt: float) -> void:
	if _todo.is_empty() or world.player.position.x > 16.0:
		return
	if not _asked:                                              # from the disk first, beside the game
		_asked = true
		for q in _todo:
			for ext in [".glb", ".webp"]:
				if ResourceLoader.exists(People + q[1] + ext) and not ResourceLoader.has_cached(People + q[1] + ext):
					ResourceLoader.load_threaded_request(People + q[1] + ext)
	_todo_t -= dt
	var close: bool = world.player.position.x < -3.0
	if _todo_t > 0.0 or world.player.position.x > 3.0:
		return
	_todo_t = 0.18 if close else 0.6
	var q: Array = _todo[0]
	for ext in [".glb", ".webp"]:
		if ResourceLoader.load_threaded_get_status(People + q[1] + ext) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not market_side(world.player.position):
			return
	_todo.pop_front()
	_come(q)

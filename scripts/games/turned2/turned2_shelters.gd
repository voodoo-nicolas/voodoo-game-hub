extends RefCounted

## Turned (3D): where she lies down by day on the road of the three (owner 2027-01-01: "a variety of shelters for the player, if they
## decide to embrace vampire-ism"). Five of them, each with something her own bed does not give:
##   crypt       the stone coffin on Cathedral Hill     for a day the sun burns her only half as much
##   shut_house  the house nobody opens, on the hill    whoever was looking for her stops looking
##   den         the dry room under the city            the rats come to her: a quarter of her Blood
##   sleeper     the sleeping car behind the station    for a day a constable knows her only from close by
##   loft        over the harbor                        for a day nobody hears her walk up behind them
## Where she slept last is where she comes to when a constable has had hold of her, or the sun (engine.shelter). On the hunter's road
## they are doors with a thought behind them. The rooms themselves: turned2_shelter_rooms.gd; the den: turned2_sewer.gd.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
## kind -> [the place it is in, the quarter its door is in, what she thinks when she finds it, what it has done for her]
const ALL := {
	"crypt": ["crypt", "hill", "sV_21", "sV_28"],
	"shut_house": ["shut_house", "hill", "sV_22", "sV_29"],
	"den": ["sewer", "sewer", "sV_23", "sV_30"],
	"sleeper": ["sleeper", "rail", "sV_24", "sV_31"],
	"loft": ["loft", "harbor", "sV_25", "sV_32"],
}

## Where its door is on the map: [place, metres].
const DOOR := {
	"crypt": ["hill", Vector2(90.0, -94.4)], "shut_house": ["hill", Vector2(34.0, -66.5)], "den": ["sewer", Vector2(-6.0, -55.6)],
	"sleeper": ["rail", Vector2(-71.0, 134.0)], "loft": ["harbor", Vector2(17.0, -9.4)],
}

var world                             # turned2_world.gd
var city                              # turned2_city.gd
var _slept := ""                      # she has just lain down here: what she thinks when she gets up
var _fled := false                    # she has come to here

func _init(p_world, p_city) -> void:
	world = p_world
	city = p_city

func embrace() -> bool:
	return world.engine.path == "embrace"

## The shelter she is in ("" = none).
func here() -> String:
	var id: String = world.area.id
	if id == "sewer":
		return "den" if world.area.spawns.has("bedside") and world.player != null and world.player.position.distance_to(world.area.spawns["bedside"][0]) < 5.5 else ""
	return id if ALL.has(id) else ""

static func known(engine, kind: String) -> bool:
	return engine.has_flag("shelter_" + kind)

## Where she comes to: [place, spawn].
func home() -> Array:
	var s: String = world.engine.shelter
	return [ALL[s][0], "bedside"] if embrace() and ALL.has(s) else ["house", "from_street"]

## Is what a bed has done for her still with her?
func rested(kind: String) -> bool:
	var r: Dictionary = world.engine.rest
	return embrace() and r.get("kind", "") == kind and float(r.get("until", 0.0)) > now()

func now() -> float:
	return world.clock.day * 24.0 + world.clock.hour

func fill() -> void:
	if not city.act.roams():
		return
	var id: String = world.area.id
	for s in ALL:
		if ALL[s][1] == id and world.area.spawns.has("from_" + s):
			city._use("shelter:" + str(s), world.area.spawns["from_" + s][0], "enter", 1.15, 1.5)
	if id == "sewer":
		var q: Vector3 = world.area.spawns["bedside"][0]
		city._use("shelter_bed", q, "rest", 1.2, 0.85)

func interact(iid: String) -> bool:
	if iid.begins_with("shelter:"):
		var s := iid.get_slice(":", 1)
		if not embrace():
			TSfx.play(world, "creak", -12.0)
			city._say_line("sV_20")
			return true
		TSfx.play(world, "creak" if s in ["crypt", "sleeper"] else "door", -6.0, 0.8)
		world._go_area(ALL[s][0], "from_street", true)
		return true
	if iid == "shelter_bed":
		if embrace():
			world.start_dialogue("shelter")
		else:
			city._say_line("sV_20")
		return true
	if iid.ends_with("_exit") and iid.trim_suffix("_exit") == world.area.id and ALL.has(world.area.id):
		var s: String = world.area.id
		TSfx.play(world, "creak" if s in ["crypt", "sleeper"] else "door", -6.0, 0.8)
		world._go_area(ALL[s][1], "from_" + s, true)
		return true
	return false

## She has lain down (the scene "shelter" in turned2_dialogues.json; the hour and the place follow from there).
func lie_down() -> void:
	var s := here()
	if s == "":
		return
	var e = world.engine
	e.hp = e.max_hp
	_slept = s
	match s:
		"shut_house":
			e.wanted = 0.0
		"den":
			e.blood = minf(e.max_blood, e.blood + e.max_blood * T.f("shelter.rats_frac"))

func _got_up() -> void:
	var e = world.engine
	var s := _slept
	_slept = ""
	e.rest = {"kind": s, "until": now() + T.f("shelter.lasts_h")}
	city._lines = [[Text.DIALOGUE[ALL[s][3]], ""]]
	if e.shelter == "" and not e.has_flag("shelter_told"):
		e.set_flag("shelter_told")
		city._lines.append([Text.DIALOGUE["sV_27"], ""])
	e.shelter = s
	world.save_game()

## The sun has had her: not to the next wall, but to where she sleeps. True: she is on her way there.
func carried() -> bool:
	if not embrace() or not ALL.has(world.engine.shelter) or not city.folk.on():
		return false
	_fled = true
	return true

func tick(_dt: float) -> void:
	world.engine.sun_k = T.f("shelter.sun_k") if rested("crypt") else 1.0
	if world.mode != "play" or not embrace() or not city.folk.on():
		return
	if _slept != "":
		_got_up()
		return
	if _fled:
		_fled = false
		city._lines = [[Text.DIALOGUE["sV_33"], ""]]
	var s := here()
	if s != "" and not known(world.engine, s):
		world.engine.set_flag("shelter_" + s)
		city._lines = [[Text.DIALOGUE[ALL[s][2]], ""]]

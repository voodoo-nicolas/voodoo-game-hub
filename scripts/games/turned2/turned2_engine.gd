extends RefCounted

## Turned: the pure game state and rules (no Nodes), so tools/test_turned.gd can run it headless.
## Health, Blood, XP, the sun's damage, death penalties, which buttons are unlocked, the Journal,
## the mission line and the sneak toggle. The world (turned_world.gd) feeds it "is the player's
## foot in the sun" and draws the result.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")

## Journal and mission texts are ids; the words live in turned_text.gd.
var area := "house"                 # "house" | "street"
var below := false                 # on the ground floor of a house with two
var pos := Vector2.ZERO            # x and z of where she stands, metres
var yaw := 0.0                      # which way she looks
var hp := 0.0
var max_hp := 0.0
var blood := 0.0
var max_blood := 0.0
var xp := 0.0
var level := 1
var day := 1                        # in-game day; vampirism_level follows it
var tolerance_bonus := 0.0          # feeding raises it (feeding is not built yet)
var feeds_today := 0
var deaths := 0
var buttons: Array = []             # unlocked face buttons: "a", later "b", "x", "y"
var dpad := false                   # the d-pad is shown (it unlocks in the prologue)
var show_bars := false              # Health/Blood/XP are shown (introduced when the sun is)
var mission := ""                   # id in turned_text MISSIONS, "" = none yet
var journal: Array = []             # ids: clue ids and turned_text JOURNAL ids, in order found
var flags: Dictionary = {}          # one-shot story flags
var items: Array = []               # ids of the things carried (turned_text ITEMS), in the order picked up
var sneaking := false
var path := ""                      # "" undecided, "fight" or "embrace": what she did in the greenhouse. Written once (choose_path)
var outfit := ""                    # which of her clothes she has on (turned2_clothes.gd), "" = those she woke up in
var coat_off := false               # the stranger's coat stays at home
var ingredients: Array = []         # what of the old man's list she has taken: "garlic", "aloe"
var quests := {}                    # the errands of the city: id -> how far she is ("go", "then", "done", "done_dark")
var found: Array = []               # what she has found lying about: "flower:<id>", "cutting:<id>", "cat:<n>", in that order
var dose_day := 0                   # the day of her last dose (phase 3, FIGHT); 0 = none yet
var with_her := ""                  # who walks with her: "" nobody, "witness" the man from the bar
var visit := ""                     # the front door of the home she is in (many households share a floor plan: turned2_folk.gd)
var wanted := 0.0                   # until then the constables look for her: day * 24 + hour (0 = nobody does; turned2_bite.gd)
var shelter := ""                   # where she has slept last on the road of the three, and where she comes to (turned2_shelters.gd)
var rest := {}                      # what that bed has done for her: {"kind", "until" day * 24 + hour}
var sun_k := 1.0                    # (not saved: what a night in the stone coffin does to the sun)
var burned_this_visit := false      # for the "it burns" line once
var draining := 0.0                 # Blood that goes just now, per second (only on the road of the thirst, out of doors by day)

const PATHS := ["fight", "embrace"]

var _since_damage := 99.0

func _init() -> void:
	reset()

func reset() -> void:
	area = "house"
	below = false
	pos = Vector2.ZERO
	max_hp = T.f("stats.max_hp")
	hp = max_hp
	max_blood = T.f("stats.max_blood")
	blood = T.f("stats.start_blood")
	xp = 0.0
	level = 1
	day = 1
	tolerance_bonus = 0.0
	feeds_today = 0
	deaths = 0
	buttons = ["a"]
	dpad = false
	show_bars = false
	mission = ""
	journal = []
	flags = {}
	items = []
	path = ""
	ingredients = []
	with_her = ""
	visit = ""
	wanted = 0.0
	outfit = ""
	coat_off = false
	shelter = ""
	rest = {}
	quests = {}
	found = []
	dose_day = 0
	sneaking = false
	burned_this_visit = false
	draining = 0.0
	_since_damage = 99.0

# ---------------------------------------------------------------- sun

## 0 on day 1 ... 5 on day 6+ (Turned's CLAUDE.md section 5).
func vampirism_level() -> int:
	return clampi(day - 1, 0, 5)

func effective_level() -> int:
	return int(floorf(maxf(0.0, float(vampirism_level()) - tolerance_bonus)))

## HP lost per second in direct sun at full strength.
func sun_dps() -> float:
	if path == "embrace":                     # who has fed walks in the sun; the emptier she is, the more it remembers her (decision P2-16)
		return sun_k * T.f("hunger.sun_dps") * clampf((0.5 - blood / maxf(1.0, max_blood)) / 0.5, 0.0, 1.0)
	if dose_day > 0 and not dose_due():       # out of the old man's list, and fresh: the sun does not know her (phase 3)
		return 0.0
	var table := T.arr("sun.dps_by_level")
	if table.is_empty():
		return 0.0
	return float(table[clampi(effective_level(), 0, table.size() - 1)])

## One frame of health: damage if the player's foot is in the sun, slow regeneration otherwise.
## `sun` is the clock's strength 0..1 (0 at night). Returns true when Health just reached 0.
func tick_health(delta: float, in_sun: bool, sun: float) -> bool:
	if in_sun and sun > 0.0:
		_since_damage = 0.0
		hp = maxf(0.0, hp - sun_dps() * sun * delta)
		if hp <= 0.0:
			return true
	else:
		_since_damage += delta
		if _since_damage >= T.f("sun.regen_delay_s") and hp < max_hp:
			hp = minf(max_hp, hp + T.f("sun.regen_per_s") * delta)
	blood = maxf(0.0, blood - (T.f("stats.blood_drain_per_s") + draining) * delta)
	return false

## Death by sun (CLAUDE.md section 6): half the Health comes back, a quarter of the Blood is lost,
## a tenth of the XP in the current level is lost (never de-levels).
func apply_death() -> void:
	deaths += 1
	hp = max_hp * T.f("death.respawn_hp_frac")
	blood = floorf(blood * (1.0 - T.f("death.blood_loss_frac")))
	var per_level := T.f("stats.xp_per_level")
	var into_level := fmod(xp, per_level)
	xp -= floorf(into_level * T.f("death.xp_loss_frac"))
	_since_damage = 99.0

# ---------------------------------------------------------------- walking and sneaking

## Metres per second. `run` 0..1: from a walk to a run (no running while sneaking).
func speed(run: float = 0.0) -> float:
	var s := T.f("player.walk_speed")
	return s * T.f("player.sneak_speed_mult") if sneaking else lerpf(s, T.f("player.run_speed"), run)

## How far (metres) an enemy could notice the player. No enemies yet: the world draws it as a ring.
func detect_radius_m() -> float:
	return T.f("sneak.sneak_detect_radius_m") if sneaking else T.f("sneak.detect_radius_m")

func noise_radius_m() -> float:
	return T.f("sneak.sneak_noise_radius_m") if sneaking else T.f("sneak.noise_radius_m")

func unlock_button(b: String) -> bool:
	if b in buttons:
		return false
	buttons.append(b)
	return true

func has_button(b: String) -> bool:
	return b in buttons

## B toggles sneaking (only once it is unlocked). Returns the new state.
func toggle_sneak() -> bool:
	if not has_button("b"):
		return false
	sneaking = not sneaking
	return sneaking

# ---------------------------------------------------------------- story

func has_flag(f: String) -> bool:
	return flags.has(f)

func set_flag(f: String) -> void:
	flags[f] = true

func clear_flag(f: String) -> void:
	flags.erase(f)

## Things the player carries. add_item / remove_item return false when nothing changed.
func has_item(id: String) -> bool:
	return id in items

func add_item(id: String) -> bool:
	if id in items:
		return false
	items.append(id)
	return true

func remove_item(id: String) -> bool:
	if not id in items:
		return false
	items.erase(id)
	return true

## Adds a Journal entry; false if it was already there.
func add_journal(id: String) -> bool:
	if id in journal:
		return false
	journal.append(id)
	return true

func set_mission(id: String) -> void:
	mission = id

## The one choice that is never taken back: false when it is already made (or no such path).
func choose_path(p: String) -> bool:
	if path != "" or not p in PATHS:
		return false
	path = p
	return true

## Something from the old man's list, taken: it holds the thirst back a little. False when she has had it already.
func take_ingredient(id: String) -> bool:
	if id in ingredients:
		return false
	ingredients.append(id)
	return true

## An errand moves on. False when it was there already.
func set_quest(id: String, at: String) -> bool:
	if quests.get(id, "") == at:
		return false
	quests[id] = at
	return true

## How far an errand is: "" = nobody has asked her yet.
func quest(id: String) -> String:
	return str(quests.get(id, ""))

func quest_done(id: String) -> bool:
	return quest(id).begins_with("done")

## Something she has found: false if she had it already.
func add_found(id: String) -> bool:
	if id in found:
		return false
	found.append(id)
	return true

func found_of(kind: String) -> int:
	var n := 0
	for f in found:
		if str(f).begins_with(kind + ":"):
			n += 1
	return n

## A dose out of the old man's list (phase 3): for some days the sun knows less about her.
func take_dose() -> void:
	dose_day = day
	tolerance_bonus = float(vampirism_level())

## The watch: a dose lasts until the day after next.
func dose_due() -> bool:
	return dose_day > 0 and day >= dose_day + 2

# ---------------------------------------------------------------- save

func to_dict() -> Dictionary:
	return {
		"area": area, "below": below, "pos": [pos.x, pos.y], "yaw": yaw, "hp": hp, "max_hp": max_hp, "blood": blood,
		"xp": xp, "level": level, "day": day, "tolerance_bonus": tolerance_bonus,
		"feeds_today": feeds_today, "deaths": deaths, "buttons": buttons.duplicate(),
		"dpad": dpad, "show_bars": show_bars, "mission": mission, "journal": journal.duplicate(),
		"flags": flags.duplicate(), "items": items.duplicate(), "sneaking": sneaking,
		"path": path, "ingredients": ingredients.duplicate(), "with_her": with_her, "visit": visit, "wanted": wanted,
		"quests": quests.duplicate(), "found": found.duplicate(), "dose_day": dose_day,
		"outfit": outfit, "coat_off": coat_off, "shelter": shelter, "rest": rest.duplicate(),
	}

func from_dict(d: Dictionary) -> void:
	reset()
	area = str(d.get("area", "house"))
	below = bool(d.get("below", false))
	if area == "house_down":                                       # (a save from before her house was one place, up to pack v3)
		area = "house"
		below = true
	var p: Array = d.get("pos", [0.0, 0.0])
	pos = Vector2(float(p[0]), float(p[1])) if p.size() >= 2 else Vector2.ZERO
	yaw = float(d.get("yaw", 0.0))
	max_hp = float(d.get("max_hp", max_hp))
	hp = clampf(float(d.get("hp", max_hp)), 1.0, max_hp)
	blood = clampf(float(d.get("blood", blood)), 0.0, max_blood)
	xp = float(d.get("xp", 0.0))
	level = int(d.get("level", 1))
	day = int(d.get("day", 1))
	tolerance_bonus = float(d.get("tolerance_bonus", 0.0))
	feeds_today = int(d.get("feeds_today", 0))
	deaths = int(d.get("deaths", 0))
	buttons = (d.get("buttons", ["a"]) as Array).duplicate()
	dpad = bool(d.get("dpad", false))
	show_bars = bool(d.get("show_bars", false))
	mission = str(d.get("mission", ""))
	journal = (d.get("journal", []) as Array).duplicate()
	flags = (d.get("flags", {}) as Dictionary).duplicate()
	items = (d.get("items", []) as Array).duplicate()
	sneaking = bool(d.get("sneaking", false)) and has_button("b")
	path = str(d.get("path", ""))                                  # (a save from before phase 1 has none of these)
	if not path in PATHS:
		path = ""
	ingredients = (d.get("ingredients", []) as Array).duplicate()
	with_her = str(d.get("with_her", ""))
	visit = str(d.get("visit", ""))
	wanted = float(d.get("wanted", 0.0))
	outfit = str(d.get("outfit", ""))
	coat_off = bool(d.get("coat_off", false))
	shelter = str(d.get("shelter", ""))
	rest = (d.get("rest", {}) as Dictionary).duplicate()
	quests = (d.get("quests", {}) as Dictionary).duplicate()       # (nor has one from before the city these)
	found = (d.get("found", []) as Array).duplicate()
	dose_day = int(d.get("dose_day", 0))

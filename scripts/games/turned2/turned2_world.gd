extends Node3D

## Turned (3D): the story in the 3D world. It is the original's turned_world.gd (same beats, same flags, same
## conditions, same dialogue data) played on foot: her house, Vellmoor's street, the bar, the harbor, the
## cigar shop, the night road. Lives in a SubViewport (turned2_game.gd); the HUD is a Control over it.
##
## Modes: "prologue" (scripted waking, only A works), "play", "closeup" (the mirror), "transition" (fade, the
## next place is built meanwhile), "dying", "gaze" (she listens to the wounded man: turned2_gaze.gd), "dialogue" (a scene from turned2_dialogues.json: the clock and she
## stand still, the camera frames whoever speaks).
## Progressive rule: walking + A (prologue) -> sun and shade -> B sneak (alley). Nothing is shown before its moment.
## Headless tests drive it through press_a(), press_b(), test_dir, sync_load and by calling _process().

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const Town = preload("res://scripts/games/turned2/turned2_town.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const Look = preload("res://scripts/games/turned2/turned2_look.gd")
const Person = preload("res://scripts/games/turned2/turned2_person.gd")
const Walker = preload("res://scripts/games/turned2/turned2_walker.gd")
const Rig = preload("res://scripts/games/turned2/turned2_camera.gd")
const Extras = preload("res://scripts/games/turned2/turned2_extras.gd")
const HudScript = preload("res://scripts/games/turned2/turned2_hud.gd")
const Engine_ = preload("res://scripts/games/turned2/turned2_engine.gd")
const SunClock = preload("res://scripts/games/turned2/turned2_sun_clock.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Save = preload("res://scripts/games/turned2/turned2_save.gd")
const InputMapper = preload("res://scripts/games/turned2/turned2_input.gd")
const DialogueScript = preload("res://scripts/games/turned2/turned2_dialogue.gd")
const Cards = preload("res://scripts/games/turned2/turned2_cards.gd")
const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
const Plans = preload("res://scripts/games/turned2/turned2_plans.gd")
const Tunnels = preload("res://scripts/games/turned2/turned2_tunnels.gd")
const Clothes = preload("res://scripts/games/turned2/turned2_clothes.gd")
const Act4 = preload("res://scripts/games/turned2/turned2_act4.gd")

const OUTDOOR := Plans.OUTDOOR
const SIGN_FONT := "res://games/turned2/art/cinzel.ttf"      # (title.ttf until v4 test 3: pretty, and nobody could read a shop by it)
const SCARF := Color(0.30, 0.31, 0.33)       # grey wool (Text.INNER.scarf)

signal pause_requested
## A stat for GameInfo: "died", "clue".
signal stat_event(kind: String)
## The place that is being built behind the black screen ("" = done).
signal loading(area_name: String)

var hosted := false
var kit_up := false           # the kit's Landing / pause menu is showing: the world stands still
var discard := false          # this world is being replaced: do not save it
var level := 1                # graphics 0..3 (turned2_look.gd)
var sync_load := false        # tests: build places at once instead of on a thread
var engine: Engine_ = Engine_.new()
var clock: SunClock = SunClock.new()
var dlg: DialogueScript = DialogueScript.new()
var hud: HudScript = null
var area: Area = null
var player: Walker = null
var mats: Mats = null
var look: Look = null
var rig: Rig = null
var extras: Extras = null
var act2: Act4 = null                 # the story from the house in the vines on (turned2_act4.gd on top of act3 on top of act2)
var lens: ShaderMaterial = null       # the screen shader on the SubViewportContainer
var mode := "prologue"
var test_dir := Vector2.ZERO  # tests push the player with this (x right, y back, from the camera)
var test_run := 0.0
var card_view: Control = null     # a zoom card (turned2_card_view.gd): the world stands still while one is open

var _her_id := ""
var _npcs: Array = []             # Walkers
var _dbg_chapter := 0
var _sun_mix := 0.0            # 0 shade ... 1 standing in the sun (eases)
var _shade_t := 0.0
var _shaded := true
var _sky_t := 0.0
var _t := 0.0
var _burn_snd_t := 0.0
var _burn_amt := 0.0
var _beat_t := 0.0
var _cand: Dictionary = {}     # what A would do now
var _pending: Array = []       # [seconds_left, Callable] timed things (unpaused play only)
var _reach_t := 0.0
# building places
var _plans := {}                  # id -> {"area": Area, "thread": Thread or null}: being planned, one place out of doors and one inside at most
var _late: Array = []             # plans nobody wants any more, whose threads are still at work
var _keep := {}                   # id -> Area, out of the tree, for the way back
var _keep_order: Array = []
# prologue
var _pro := "black"
var _pt := 0.0
var _pro_flag := {}
# close-up
var _cu := "in"
var _cu_t := 0.0
# transition
var _tr_phase := 0
var _tr_t := 0.0
var _tr_area := ""
var _tr_spawn := ""
var _tr_shift := Vector3.ZERO
var _tr_save := false
var _tr_hour := -1.0           # a story hour to jump to while the screen is black (-1 = none)
var _tr_hold := 0.0            # seconds to stay black after the new area is loaded (a blackout)
# the man who follows you (scene 3), the witness beside you, the shopkeeper on the road
var _follower: Walker = null
var _fol_state := "off"        # off, exit, wait_far, tail, lane, mouth, flee, frozen, witness, leader, behind, companion
var _marked: Array = []            # ids with a golden marker now (see _marked_ids)
var _marked_low := false           # ... seen from the ground floor
var _fol_trail: Array = []     # where the player has walked (the man walks the same way, lagging behind)
var _fol_t := 0.0
var _fol_steps := 0
var _fol_still := 0.0
var _fol_stuck := 0.0
var _fol_side := 1.0
var _fol_detour := 0.0
var _fol_last_pp := Vector3.ZERO
var _fol_quiet := false
var _hunger := 0.0             # 0..1, eased towards the flag "hungry" (the blood on the forest path)
var _hun_t := 0.0
var _watch_t := 0.0            # the watch's tick
var _bark_t := 6.0             # the next far-off dog
# dying
var _die_t := 0.0
var _die_done := false
# throb
var _throb_t := -1.0
var _throb := 0.0
# dialogue
var _dlg_dir_prev := 0
var _dlg_area := ""            # an "area:" effect waits until the scene is over
var _dlg_hour := -1.0          # so does an "hour:" one (-1 = none)
var _dlg_hold := 0.0           # ... and "hold:" (seconds the screen stays black on the way)
var _dlg_journal := 0
var _dlg_items := 0
var _dlg_who := "-"
# lying down
var _pose := "stand"            # "stand", "lying", "sitting" (bed and cot)
var _pose_at := ""              # "bed" or "cot"

func _ready() -> void:
	InputMapper.ensure_actions()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if mats == null:
		mats = Mats.new()
		mats.setup(level, Mats.load_arrays(Mats.size_for(level)))
	look = Look.new()
	add_child(look)
	look.build(level, mats)
	rig = Rig.new()
	rig.world = self
	add_child(rig)
	extras = Extras.new()
	extras.world = self
	add_child(extras)
	act2 = Act4.new(self)

func _exit_tree() -> void:
	_sweep(true)
	for id in _keep:
		if is_instance_valid(_keep[id]):
			_keep[id].free()
	_keep.clear()

func attach_hud(h: HudScript) -> void:
	hud = h
	hud.engine = engine
	hud.world = self
	hud.a_pressed.connect(press_a)
	hud.b_pressed.connect(press_b)
	hud.pause_pressed.connect(_request_pause)
	hud.dialogue_option.connect(_on_dialogue_option)
	hud.card_requested.connect(show_card)
	hud.item_used.connect(use_item)
	hud.looked.connect(rig.look_by)
	hud.zoomed.connect(rig.zoom_by)

## The zoom card's screen (turned2_card_view.gd).
func attach_card_view(v: Control) -> void:
	card_view = v
	if hud != null:
		card_view.title_font = hud.title_font()
		card_view.book_font = hud.body_font()

## Something she carries is used, straight from the inventory.
func use_item(id: String) -> void:
	if discard or not engine.has_item(id):
		return
	hud.close_menu()
	if id == "garlic":
		if area.id != "house" or not start_dialogue("home_garlic_eat"):
			hud.say(Text.INNER["garlic_home"])

func _card_open() -> bool:
	return card_view != null and card_view.is_open

## Opens a zoom card (turned2_cards.json) over everything; the world stands still until it is closed
## (a tap, A or Esc). False if there is no such card.
func show_card(id: String) -> bool:
	if card_view == null or discard or not card_view.open(id):
		return false
	engine.set_flag(Cards.seen_flag(id))
	if hud != null:
		hud.release_inputs()
	return true

func _lens(n: String, v: Variant) -> void:
	if lens != null:
		lens.set_shader_parameter(n, v)

# ---------------------------------------------------------------- starting

## A new game: the prologue in the bed.
func begin_new() -> void:
	engine.reset()
	clock = SunClock.new()
	dlg.stop()
	hud.hide_dialogue()
	hud.engine = engine
	_pro = "black"
	_pt = 0.0
	_pro_flag = {}
	mode = "prologue"
	_load_area("house")
	_lie_down("bed")
	for part in ["dpad", "a", "b", "run", "bars", "mission", "menu"]:
		hud.set_revealed(part, false)
	engine.set_mission("wake")
	hud.a_label = ""
	hud.fade = 1.0
	_lens("lids", 1.0)
	_lens("blur", 1.0)
	_update_sky(true)

## Testing only (the bot, the menu pictures, F6 in a debug build): starts at a chapter as if all before it had been played.
const CHAPTERS := {"bedroom": ["house", "bedside"], "street": ["street", "from_house"], "home": ["house", "from_street"],
	"harbor": ["harbor", "from_city"], "storeroom": ["cigar_shop", "storeroom"], "road": ["night_road", "start"],
	"priest": ["priest_house", "door"], "list": ["cigar_shop", "from_harbor"], "garlic": ["house", "from_street"], "park": ["street", "from_house"], "greenhouse": ["greenhouse", "door"],
	"midnight": ["street", "from_apothecary"], "church": ["street", "from_house"], "name": ["street", "from_church"],
	"walk_home": ["street", "from_greenhouse"], "noon": ["house", "bedside"], "visit": ["house", "from_street"], "lesson": ["street", "lesson"],
	"monday": ["house", "parlour"], "dawn": ["street", "by_chain"], "tuesday": ["street", "from_house"], "roam": ["street", "market"],
	"fourth": ["house", "bedside"], "trail": ["street", "from_passage"], "accept": ["street", "from_passage"], "roam_fed": ["street", "market"]}
const LATE := ["priest", "list", "garlic", "park", "greenhouse"]        # in their order
const FIGHT := ["midnight", "church", "name"]                          # phase 2, one road ...
const EMBRACE := ["walk_home", "noon", "visit", "lesson"]               # ... and the other
const FIGHT3 := ["monday", "dawn", "tuesday", "roam"]                   # phase 3, again one road ... ("roam": the story lets her go)
const EMBRACE3 := ["fourth", "trail", "accept", "roam_fed"]             # ... and the other

func jump_to(chapter: String) -> void:
	engine.reset()                        # nothing is left of the chapter she was in
	_ending = -1.0
	hud.closeup = 0.0
	_pro = "done"
	hud.hide_dialogue()
	dlg.stop()
	for f in ["control", "mirror", "thought_started", "thought", "pockets"]:
		engine.set_flag(f)
	engine.dpad = true
	engine.journal = ["neck", "pockets", "towel", "calendar", "coat", "note"]
	engine.items = ["note"]
	engine.set_mission("go_bar")
	var after: Array = FIGHT + EMBRACE + FIGHT3 + EMBRACE3
	if chapter in ["home", "harbor", "storeroom", "road"] + LATE + after:
		for f in ["bar_scene", "bar_thrown", "followed", "witness_met", "witness_home", "matches_home"]:
			engine.set_flag(f)
		_home_mission()
	if chapter in ["harbor", "storeroom", "road"] + LATE + after:
		for f in ["matches_shown", "watch_found", "scarf", "coat_left"]:
			engine.set_flag(f)
		engine.items = ["note", "matches", "watch"]
		engine.set_mission("priest" if chapter == "road" else "cigar")
		clock.skip_to(22.5)
	if chapter == "storeroom":
		for f in ["shop_scene", "blackout", "witness_gone"]:
			engine.set_flag(f)
	if chapter in LATE:
		_jump_late(LATE.find(chapter))
	elif chapter in after:
		_jump_late(LATE.size())
		_jump_after(chapter)
		if chapter in FIGHT3 + EMBRACE3:
			_jump_third(chapter)
	hud.fade = 1.0
	_lens("lids", 0.0)
	_lens("blur", 0.0)
	if _pose != "stand":
		_stand_up("bedside")
	for p in ["dpad", "a", "run", "mission", "menu"]:
		hud.set_revealed(p, true)
	mode = "play"
	_go_area(CHAPTERS[chapter][0], CHAPTERS[chapter][1], false)

## As if everything up to the house in the vines (0), the list (1), her hall (2), the park (3) or the greenhouse (4) were over.
func _jump_late(n: int) -> void:
	for f in ["shop_scene", "blackout", "witness_gone", "storeroom_scene", "watch_shown", "watch_broken", "senses", "sense1", "sense2", "sense3", "sense4",
			"walk1", "walk2", "walk3", "gate", "branch", "owner_behind", "house", "house_reached"]:
		engine.set_flag(f)
	engine.items = ["note", "matches"]
	engine.show_bars = true
	for j in ["cigar", "matches", "watch", "shop", "watch_burn", "road", "arm", "house"]:
		engine.add_journal(j)
	engine.set_mission("priest_in")
	var steps := [["met_old_man", "slept_there", "left_old_man"], ["list_got"], ["garlic_given", "list_crossed", "told_truth"], ["gate_seen", "blood_smelled", "rail_found", "park_bench", "park_drops", "greenhouse_in"]]
	for i in mini(n, steps.size()):
		for f in steps[i]:
			engine.set_flag(f)
	if n >= 1:
		engine.set_mission("to_shop")
		clock.skip_to(18.6)
	if n >= 2:
		engine.items.append_array(["list", "watch_cloth"])
		engine.set_mission("home_list")
		clock.skip_to(20.5)
	if n >= 3:
		engine.take_ingredient("garlic")
		engine.with_her = "witness"
		engine.set_mission("greenhouse" if n == 3 else "blood")
		clock.skip_to(22.0)
	if n >= 4:
		engine.set_flag("hungry")

## ... and as if she had chosen in the greenhouse, and lived through what comes before this chapter on that road.
func _jump_after(chapter: String) -> void:
	var good := chapter in FIGHT + FIGHT3
	engine.clear_flag("hungry")
	for f in ["gh1", "gh2", "gh3", "met_hunter", "left_greenhouse"]:
		engine.set_flag(f)
	engine.choose_path("fight" if good else "embrace")
	for j in ["coat_his", "watch_why"] + ([] if good else ["dont_go"]):
		engine.add_journal(j)
	var n := FIGHT.find(chapter) if good else EMBRACE.find(chapter)
	if n < 0:                                                 # (phase 3: all of them)
		n = 9
	if good:
		engine.take_ingredient("aloe")
		engine.set_flag("light_seen")
		engine.set_mission("healer")
		clock.skip_to(23.5)
		if n >= 1:
			for i in ["kalanchoe", "cactus", "rosemary", "dandelion", "honeysuckle", "dragons_tongue", "morning_glory", "nightshade"]:
				engine.take_ingredient(i)
			for f in ["list_five", "healed"]:
				engine.set_flag(f)
			for j in ["healer", "two_drops"]:
				engine.add_journal(j)
			engine.set_mission("church")
			clock.skip_to(19.0)
		if n >= 2:
			for f in ["church_door", "clerk_met", "tree_read", "clerk_done"]:
				engine.set_flag(f)
			engine.add_journal("cousins")
			engine.set_mission("name")
			clock.skip_to(20.0)
		return
	engine.blood = engine.max_blood
	engine.set_mission("home_fed")
	clock.skip_to(1.0)
	if n >= 1:
		for f in ["parasol_met", "home_talk"]:
			engine.set_flag(f)
		engine.with_her = ""
		engine.set_mission("noon")
		clock.skip_to(12.0)
	if n >= 2:
		for f in ["noon_woke", "noon1", "noon2", "noon3"]:
			engine.set_flag(f)
		engine.add_journal("noon")
		engine.blood = engine.max_blood * 0.42
		engine.set_mission("knock")
		clock.skip_to(21.0)
	if n >= 3:
		for f in ["visited", "taught"]:
			engine.set_flag(f)
		for j in ["parasol_woman", "the_three"]:
			engine.add_journal(j)
		engine.set_mission("bench")
		clock.skip_to(23.5)

## ... and phase 2 on that road, and what comes before this chapter of phase 3.
func _jump_third(chapter: String) -> void:
	var good := chapter in FIGHT3
	var n := FIGHT3.find(chapter) if good else EMBRACE3.find(chapter)
	for f in ["part2_over", "tbc2_said", "part3", "seen:market"] + (["letters_il", "letters_it", "lilith"] if good else ["lesson", "first_lives", "lesson_home"]):
		engine.set_flag(f)
	engine.set_mission("knock3")
	if good:
		engine.with_her = ""
		engine.add_journal("lilith")
	else:
		engine.blood = engine.max_blood * 0.8
		engine.unlock_button("b")
		engine.set_flag("alley")
	clock.skip_to(19.5 if good else 20.5)
	if n == 0:
		return
	engine.set_flag("knocked3")
	if good:
		for f in ["met_silver", "said_cost", "dose_ready"]:
			engine.set_flag(f)
		for j in ["invitation", "new_watch"]:
			engine.add_journal(j)
		engine.add_item("watch_new")
		engine.day = maxi(engine.day, int(clock.day))
		engine.take_dose()
		engine.with_her = "witness"
		engine.set_mission("first_light")
		clock.skip_to(22.0)
		if n >= 2:
			for f in ["lucia_waited", "lucia_seen"]:
				engine.set_flag(f)
			engine.take_ingredient("lucia")
			engine.add_journal("lucia")
			engine.set_mission("clock_nine")
			clock.skip_to(20.6)
		if n >= 3:
			engine.add_journal("bait")
	else:
		engine.set_flag("asked_fourth")
		engine.set_mission("blood3")
		if n >= 2:
			for f in ["blood3_0", "blood3_1", "blood3_2", "found_fourth", "saved_fourth"]:
				engine.set_flag(f)
			engine.add_journal("fourth")
			engine.set_mission("clock3")
		if n >= 3:
			for j in ["accepted", "why_me"]:
				engine.add_journal(j)
	if n >= 3:
		for f in ["clock_met", "part3_over", "tbc3_said"]:
			engine.set_flag(f)
		engine.with_her = ""
		engine.set_mission("")
		clock.skip_to(22.0)

## Continues from the autosave. Returns false (and does nothing) if there is none.
func resume() -> bool:
	var d := Save.read()
	if d.is_empty():
		return false
	engine.from_dict(d["state"])
	clock.from_dict(d.get("clock", {}))
	hud.engine = engine
	if not engine.has_flag("control"):
		return false
	mode = "play"
	_pro = "done"
	dlg.engine = engine
	dlg.clock = clock
	dlg.from_dict(d.get("dialogue", {}))
	if dlg.active:
		mode = "dialogue"
		_dlg_id = dlg.scene_id
		_dlg_journal = engine.journal.size()
		_dlg_items = engine.items.size()
	if engine.has_flag("mirror"):
		engine.set_flag("thought_started")
		engine.set_flag("thought")
	_load_area(engine.area)
	var at := Vector3(engine.pos.x, area.low if engine.below else 0.0, engine.pos.y)
	at.y = area.ground(at)
	if not area.bounds.has_point(at + Vector3(0, 0.6, 0)):
		at = area.spawns.values()[0][0]
	player.put(at, engine.yaw)
	_restore_hud()
	if dlg.active:
		hud.show_dialogue(dlg.view())
	hud.fade = 0.0
	_lens("lids", 0.0)
	_lens("blur", 0.0)
	rig.snap(player.yaw)
	_update_sky(true)
	_on_area_ready()
	if dlg.active:
		act2.replay()
		_stage(true)
	return true

func _restore_hud() -> void:
	hud.set_revealed("dpad", engine.dpad)
	hud.set_revealed("a", true)
	hud.set_revealed("b", engine.has_button("b"))
	hud.set_revealed("run", engine.has_flag("mirror"))
	hud.set_revealed("bars", engine.show_bars)
	hud.set_revealed("mission", engine.mission != "" or engine.has_flag("mirror"))
	hud.set_revealed("menu", not engine.journal.is_empty() or not engine.items.is_empty())

# ---------------------------------------------------------------- places

static func _planned(id: String, a: Area, lv: int) -> void:
	var plan: Object = Plans.planner(id)
	plan.plan(a, id)
	a.planner = plan
	a.light = Mats.Air.read(id, lv)

## Starts planning a place on a thread (or finds it ready).
func _begin_load(id: String) -> void:
	if _keep.has(id) or _plans.has(id):
		return
	for other in _plans.keys():                             # (somebody at a door must not have to wait for the quarter behind it)
		if (other in OUTDOOR) == (id in OUTDOOR):
			_drop_plan(other)
	var p := {"area": Area.new(), "thread": null}
	_plans[id] = p
	if sync_load or OS.has_feature("web"):       # (no threads in a browser)
		_planned(id, p.area, level)
	else:
		Town.Area.Build._load_props()             # (two threads must not read them at once)
		p.thread = Thread.new()
		p.thread.start(_planned.bind(id, p.area, level), Thread.PRIORITY_LOW if id in OUTDOOR and mode != "transition" else Thread.PRIORITY_NORMAL)

func _planned_yet(id: String) -> bool:
	return _plans.has(id) and (_plans[id].thread == null or not _plans[id].thread.is_alive())

func _load_ready(id: String) -> bool:
	return _keep.has(id) or _planned_yet(id)

func _drop_plan(id: String) -> void:
	if _plans.has(id):
		_late.append(_plans[id])
		_plans.erase(id)

## Plans that came to nothing go as soon as their threads are through.
func _sweep(all: bool = false) -> void:
	if all:
		for id in _plans.keys():
			_drop_plan(id)
	for p in _late.duplicate():
		if p.thread != null and p.thread.is_alive() and not all:
			continue
		if p.thread != null:
			p.thread.wait_to_finish()
		if is_instance_valid(p.area) and not p.area.is_inside_tree():
			p.area.free()
		_late.erase(p)

func _sign_font() -> Font:
	return load(SIGN_FONT) if ResourceLoader.exists(SIGN_FONT) else ThemeDB.fallback_font

func _take_plan(id: String) -> Area:
	if _keep.has(id):
		var k: Area = _keep[id]
		_keep.erase(id)
		_keep_order.erase(id)
		return k
	_begin_load(id)
	var p: Dictionary = _plans[id]
	if p.thread != null:
		p.thread.wait_to_finish()
	_plans.erase(id)
	p.area.finish(mats, _sign_font(), [70.0, 110.0, 0.0, 0.0][level])
	return p.area

## The covered ways between the quarters (turned2_tunnels.gd). While she walks towards one the place
## at its other end is planned on a thread, then made a few milliseconds a frame; in the middle of the way it takes this
## one's stead: no black screen, and she does not even slow down.
func _tick_ways() -> void:
	if not _late.is_empty():
		_sweep()
	if mode != "transition" and _tick_links():
		return
	if area.id not in Plans.CITY or not act2.ways_open() or mode == "transition":      # (on her way somewhere already: that plan must not be dropped for the next quarter's)
		return
	var way := Tunnels.next(player.position, area.id)        # [metres to its middle, the place at its other end, the middle]
	if way.is_empty():
		return
	var other: String = way[1]
	if way[0] > 24.0:
		for id in _plans:                                   # what is half done is finished first: the market lies between three ways, and on
			if id in Plans.CITY and id != other:             # the way across it each of them is the nearest for a while
				var d := Tunnels.to_middle(player.position, area.id, id)
				if d < INF:
					way[0] = minf(d, T.f("world.ahead_m"))
					other = id
				break
		if _quarters_kept() < 3 and not _plans.has(other) and not _keep.has(other) and not _heads_for(way[2]):
			return                                          # (no room for all of them here: only the one she walks towards)
	if not _keep.has(other):
		if way[0] > T.f("world.ahead_m"):
			return
		_build_ahead(other, way[0])
	if mode == "play" and Tunnels.owner(player.position) == other:
		if _keep.has(other):
			_change_quarter(other)
		else:                                               # (she was faster than the machine: the old way, behind a black screen)
			_go_area(other, "", true)

## A little more of the place she walks towards (d metres to the middle of the way).
func _build_ahead(other: String, d: float) -> void:
	_begin_load(other)
	if not _planned_yet(other):
		return
	var p: Dictionary = _plans[other]
	if p.thread != null:
		p.thread.wait_to_finish()
		p.thread = null
	var until := Time.get_ticks_usec() + int([3000, 4000, 5000, 6000][level] if d > 14.0 else 14000)
	while Time.get_ticks_usec() < until:
		if p.area.finish_some(mats, _sign_font(), [70.0, 110.0, 0.0, 0.0][level]):
			_plans.erase(other)
			_store(p.area)
			break

## The same for the ways to the harbor and to the old road (owner 2027-01-02: "one continuous"). Those places have metres of
## their own, so she is moved over by the difference in the moment the one takes the other's stead. True: a link had the turn.
func _tick_links() -> bool:
	var q: Array = []
	var d := INF
	for l in Tunnels.links(area.id):
		if act2.link_open(l[0].name):
			var m := _flat(player.position - l[2])
			if m < d:
				d = m
				q = l
	if q.is_empty() or d > T.f("world.ahead_m"):
		return false
	var other: String = q[1]
	if not _keep.has(other):
		if d > 24.0 and not _plans.has(other) and area.id in Plans.CITY and act2.ways_open():
			var way := Tunnels.next(player.position, area.id)
			if not way.is_empty() and way[0] < d and not _heads_for(q[2]):      # (the church square: two ways out, one is nearer)
				return false
		_build_ahead(other, d)
	if mode == "play" and Tunnels.link_past(q[0], area.id, player.position):
		var by: Vector3 = Tunnels.link_shift(q[0], other) - Tunnels.link_shift(q[0], area.id)
		if _keep.has(other):
			_change_quarter(other, by)
			hud.place(act2.title())
		else:
			_go_area(other, "", true)
			_tr_shift = by
	return true

func _change_quarter(id: String, by: Vector3 = Vector3.ZERO) -> void:
	var v := _vel
	_load_area(id)
	_vel = v
	if by != Vector3.ZERO:
		player.position += by
		rig.shift(by)
	player.position.y = area.ground(player.position)
	_update_sky(true)
	act2.arrive()
	_on_area_ready()
	save_game()

## Is she on her way to this point?
func _heads_for(p: Vector3) -> bool:
	return _vel > 0.5 and Vector2(sin(player.yaw), cos(player.yaw)).dot(Vector2(p.x - player.position.x, p.z - player.position.z).normalized()) > 0.5

## How many quarters of the city may wait out of sight. A quarter takes a small PC 24 seconds to build and 30 MB to keep: with one
## kept, as it was, a walk over the market built three of them again and again, and that alone took 5 ms of every picture.
func _quarters_kept() -> int:
	return 4 if OS.has_feature("pc") and not OS.has_feature("web") else [2, 2, 3, 3][level]

func _store(a: Area) -> void:
	_keep[a.id] = a
	_keep_order.append(a.id)
	var quarters: Array = _keep_order.filter(func(id): return id in Plans.CITY)
	var others: Array = _keep_order.filter(func(id): return not id in Plans.CITY)
	while others.size() > [1, 1, 2, 3][level]:
		_forget(others.pop_front())
	while quarters.size() > _quarters_kept():                 # the one that is furthest from her goes
		var worst := ""
		var far := -1.0
		for id in quarters:
			var d := INF
			for from in Plans.CITY:
				d = minf(d, Tunnels.to_middle(player.position, from, id)) if player != null else 0.0
			if id != a.id and d > far:
				far = d
				worst = id
		quarters.erase(worst)
		_forget(worst)

func _forget(id: String) -> void:
	_keep_order.erase(id)
	_keep[id].free()
	_keep.erase(id)

func _load_area(id: String) -> void:
	for n in _npcs:
		n.queue_free()
	_npcs = []
	if _follower != null:
		_follower.queue_free()
	_follower = null
	_fol_state = "off"
	extras.clear()
	act2.clear()
	if area != null and area.id != id:
		var next := _take_plan(id)
		remove_child(area)
		_store(area)
		area = next
		add_child(area)
	elif area == null:
		area = _take_plan(id)
		add_child(area)
	engine.area = id
	look.set_area(area.look)
	look.set_light(area.light)
	look.set_lamps(area.lamps, [0, 1, 4, 8][level])
	_make_her()
	_fill_people()
	extras.fill(area)
	_apply_item_state()
	_shaded = true
	_shade_t = 0.0

## Her figure, in the clothes of the place: the stranger's coat everywhere but at home, from the moment she has found it
## ("You are still wearing it", hunter_meet).
func _make_her() -> void:
	var want := Clothes.figure(engine, area.id == "house")
	if player == null or _her_id != want:
		var at := Vector3.ZERO
		var yw := 0.0
		if player != null:
			at = player.position
			yw = player.yaw
			player.queue_free()
		player = Walker.new()
		player.set_up(want, level, mats, area)
		player.collision_layer = 0
		player.collision_mask = Walker.L_WALL | Walker.L_PEOPLE
		player.id = "you"
		add_child(player)
		player.put(at, yw)
		player.who.skin.set_shader_parameter("marks", 1.0)
		player.who.stepped.connect(_her_step)
		_her_id = want
	player.area = area
	if engine.has_flag("scarf") and not player.who.wears("scarf"):
		player.who.wear("scarf", SCARF, mats)
	elif not engine.has_flag("scarf"):
		player.who.take_off("scarf")
	for mi in Person._find_meshes(player.who):
		mi.layers = Rig.L_HER
	if _pose != "stand":
		_stand_up("")
	_pose = "stand"
	player.who.idle_clip = "Idle_Loop"
	player.visible = true

## Everyone who belongs to the place: [spot or path, figure, id, options].
func _fill_people() -> void:
	if act2.people():
		return
	match area.id:
		"street":
			_someone("watcher", "watcher", "watcher", {"stare": true, "knows": 2, "clue": "watcher", "clip": "Idle_FoldArms_Loop"})
			_someone("vendor", "vendor", "vendor", {})
			_someone("coachman", "coachman", "coachman", {})
			_someone("lamplighter", "lamplighter", "lamplighter", {"clip": "Idle_Rail_Loop"})
			_someone("parasol", "parasol", "parasol", {})
			_someone("newspaper", "newspaper", "newspaper", {})
			if level > 0:
				_someone("gent", "gent", "", {})
				_someone("maid", "maid", "", {})
				_someone("widow", "widow", "", {})
		"bar":
			_someone("keeper", "tavernkeep", "tavernkeep", {"stare": true, "knows": 2, "afraid": true})
			_someone("patron_0", "patron1", "patron", {"afraid": true, "knows": 1, "sit": true})
			_someone("patron_1", "patron2", "patron", {"afraid": true, "knows": 1, "sit": true})
			_someone("patron_2", "docker", "patron", {"afraid": true, "knows": 1, "sit": true})
			_someone("patron_3", "newspaper", "patron", {"afraid": true, "knows": 1})
			_someone("patron_4", "gent", "patron", {"afraid": true, "knows": 1, "sit": true})
		"cigar_shop":
			_someone("keeper_stool" if engine.has_flag("blackout") else "keeper", "shopkeeper", "shopkeeper", {"stare": true, "knows": 2, "sit": engine.has_flag("blackout")})
		"harbor":
			_someone("docker_0", "docker", "", {"clip": "Fixing_Kneeling"})
			_someone("docker_1", "docker", "", {})

func _someone(at: String, glb: String, id: String, o: Dictionary) -> Walker:
	var w := Walker.new()
	w.set_up(glb, level, mats, area)
	w.id = id
	w.stare = bool(o.get("stare", false))
	w.afraid = bool(o.get("afraid", false))
	w.knows = int(o.get("knows", 0))
	w.clue = str(o.get("clue", ""))
	add_child(w)
	if area.paths.has(at):
		w.path = area.paths[at]
		w.put(w.path[0], 0.0)
		w.who.walk_clip = "Walk_Formal_Loop" if glb in ["gent", "parasol", "widow"] else "Walk_Loop"
	else:
		w.put(area.spots[at][0], area.spots[at][1])
	if bool(o.get("sit", false)):
		w.seated = true
		w.who.play("Sitting_Idle_Loop", 0.0)
	elif o.has("clip"):
		w.stand(str(o.clip))
	_npcs.append(w)
	if glb == "parasol":
		extras.carry_parasol(w)
	return w

## Which clue items are taken (not drawn), from the engine's state.
func _apply_item_state() -> void:
	if area == null:
		return
	var show := {
		"scarf": engine.has_flag("witness_home") and not engine.has_flag("scarf"),
		"matches": engine.has_flag("matches_home") and not engine.has_item("matches"),
		"coat": true,
		"towel": true,
	}
	for n in area.things:
		area.things[n].visible = bool(show.get(n, true))
	act2.things()
	_marked = ["?"]
	_update_marks()

## The golden markers: the things the current mission is about (owner 2026-11-03: wake up, the mirror,
## then the towel and the coat, then at home the coat, the matches on the nightstand and the scarf).
func _marked_ids() -> Array:
	if not engine.has_flag("control"):
		return []
	var ids: Array = []
	match engine.mission:
		"mirror":
			ids = ["mirror"]
		"find_out":
			if not engine.journal.has("towel"):
				ids.append("towel")
			if not engine.has_item("note"):
				ids.append("coat")
		"see_coat":
			ids = ["coat"]
		"get_matches":
			ids = ["matches"]
		"cover_neck":
			ids = ["scarf"]
	return ids

## The way out of the place she is in, when the story goes on outside.
func way_out() -> Array:
	return ["front_door"] if area.id == "house" else []

func _way_ids() -> Array:
	var ids := _marked_ids()
	var here: Array = []
	for i in ids:
		if not area.interact(i).is_empty():
			here.append(i)
		elif area.id == "street":                             # (they are all in her house)
			here.append("house_door")
	match engine.mission:
		"go_bar":
			here.append_array(["bar_door"] if area.id == "street" else way_out())
		"go_home":
			if area.id == "street":
				here.append("house_door")
		"cigar":
			if area.id == "harbor":
				here.append("cigar_door")
			elif act2.to_shop_with_him():
				here.append_array(act2.gate("quay") if area.id == "street" else way_out())
		"to_priest", "priest_in":
			if area.id == "night_road":
				here.append("npc:owner" if _led() else "priest_door")
			elif area.id == "harbor":
				here.append_array(act2.gate("woods"))
	here.append_array(act2.ways())
	return here

## On the night road: he walks ahead and she follows his lantern, until they stand before the house.
func _led() -> bool:
	return _fol_state == "leader" and not engine.has_flag("house_reached")

func _update_marks() -> void:
	if area == null:
		return
	var ids := _way_ids()
	var under := area.below(player.position)
	if ids == _marked and under == _marked_low:
		return
	_marked = ids
	_marked_low = under
	extras.set_marks(_places_of(ids))

## Where these are, seen from where she stands: what is on the other floor lies at the stairs.
func _places_of(ids: Array) -> Array:
	var under := area.below(player.position)
	var pts: Array = []
	for i in ids:
		var p := _place_of(i)
		if p == Vector3.INF:
			continue
		if area.below(p) != under:
			p = area.stair_ways[1 if under else 0]
		if not p in pts:
			pts.append(p)
	return pts

## Where the story goes on, for the compass: what is marked, or else the way there.
func goal_points() -> Array:
	if area == null or player == null or not engine.has_flag("control"):
		return []
	var pts := _places_of(_way_ids())
	return pts if not pts.is_empty() else _places_of(_further())

## The errands of the city, for the compass (silver, and smaller).
func side_points() -> Array:
	return act2.city.points() if area != null and player != null and mode in ["play", "transition"] else []

## Is that goal the stairs? 1 = up them, -1 = down.
func goal_floor(p: Vector3) -> int:
	var at: int = area.stair_ways.find(p)
	return 0 if at < 0 else (-1 if at == 0 else 1)

## What the golden lights do not show but the compass does: whom to ask, where to wait, which door leads on.
func _further() -> Array:
	var goal: String = engine.mission
	if act2.chosen():
		return act2.further()
	match area.id:
		"house":
			if goal in ["show_matches", "home_list", "home_fed", "rest_of_list"]:
				return ["npc:witness"]
			return ["front_door"] if goal in ["cigar", "go_home", "follower"] else []
		"street":
			if goal == "follower":
				return ["npc:follower"] if _fol_state in ["mouth", "frozen"] else ["lane"]
			if goal == "cigar" and act2.to_shop_with_him():
				return act2.gate("quay")
			return ["house_door"] if goal in ["cigar", "show_matches", "rest_of_list", "find_out"] else []
		"bar":
			return ["npc:tavernkeep"] if goal == "go_bar" else ["bar_exit"]
		"bakery":
			return ["bakery_exit"]
		"harbor":
			if goal == "home_list":
				return act2.gate("quay")
			return act2.gate("woods") if goal == "to_priest" else ["cigar_door"]
		"night_road":
			if engine.has_flag("left_old_man"):
				return act2.gate("woods")
			return ["npc:owner"] if _led() else ["priest_door"]
		"cigar_shop":
			return ["cigar_exit"] if goal in ["to_priest", "home_list"] else ["npc:shopkeeper"]
		"priest_house":
			return ["ph_door"] if goal in ["to_shop", "home_list"] else ["npc:oldman"]
		"greenhouse":
			return ["greenhouse_exit"] if goal in ["rest_of_list", "home_fed"] else ["npc:wounded"]
	return []

## Where the light hangs for a thing or a person ("npc:<id>") of this place. INF = not here.
func _place_of(i: String) -> Vector3:
	if i.begins_with("npc:"):
		var w := speaker(i.substr(4))
		return w.position + Vector3(0, 1.62 if w.seated else 2.02, 0) if w != null else Vector3.INF
	if i.begins_with("at:"):                                 # a place with no light over it
		var q: Array = area.spots.get(i.substr(3), area.spawns.get(i.substr(3), []))
		return q[0] if not q.is_empty() else Vector3.INF
	if i == "lane":                                          # round the corner of the side lane
		return area.spots["lane_hide"][0] if area.spots.has("lane_hide") else Vector3.INF
	return area.interact(i).get("mark", Vector3.INF)

## At home with the witness: see the coat, take the matches, cover the marks, then show him.
func _home_mission() -> void:
	if not engine.has_flag("witness_home") or engine.has_flag("matches_shown"):
		return
	if not engine.has_flag("watch_found"):
		engine.set_mission("see_coat")
	elif not engine.has_item("matches"):
		engine.set_mission("get_matches")
	elif not engine.has_flag("scarf"):
		engine.set_mission("cover_neck")
	else:
		engine.set_mission("show_matches")

# ---------------------------------------------------------------- the sky

## Where the sun stands: up in the east (+x), high in the south (+z), down in the west.
func sun_dir() -> Vector3:
	var k := (clock.hour - T.f("sun.sunrise_hour") + 0.4) / (T.f("sun.sunset_hour") - T.f("sun.sunrise_hour") + 0.8)
	var a := clampf(k, -0.1, 1.1) * PI
	return Vector3(cos(a) * 0.82, sin(a) * 0.84, 0.30 + 0.28 * sin(a)).normalized()

func moon_dir() -> Vector3:
	var a := clampf(clock.moon_progress(), 0.02, 0.98) * PI
	return Vector3(cos(a) * 0.80, 0.24 + sin(a) * 0.62, 0.46).normalized()

func _update_sky(now: bool = false) -> void:
	_sky_t -= get_process_delta_time()
	if _sky_t > 0.0 and not now:
		return
	_sky_t = [1.6, 0.8, 0.35, 0.25][level]
	var h := clock.hour
	var dusk := maxf(1.0 - absf(h - T.f("sun.sunset_hour") + 0.35) / 1.25, 1.0 - absf(h - T.f("sun.sunrise_hour") - 0.45) / 1.15)
	look.lens = lens
	look.set_time(clock.intensity(), clampf(dusk, 0.0, 1.0), clock.moon_level(), sun_dir(), moon_dir())

# ---------------------------------------------------------------- input

## Where she is pushed: x right, y back, as the camera sees it; and how hard (0..1).
func _input_dir() -> Vector2:
	var d := Input.get_vector("tn_left", "tn_right", "tn_up", "tn_down")
	return (d + test_dir).limit_length(1.0)

## She walks, briskly; she runs only while the run button is held (owner 2026-12-27).
func _run_want() -> float:
	if test_run > 0.0:
		return test_run
	return 1.0 if Input.is_action_pressed("tn_run") else 0.0

func _unhandled_input(event: InputEvent) -> void:
	key_event(event)

## The keyboard (the game hands events on: the world sits in a SubViewport).
func key_event(event: InputEvent) -> bool:
	if kit_up or discard or event.is_echo():
		return false
	if event.is_action_pressed("tn_pause"):
		# used here: else the app's Settings also turns Esc into "back" and closes the pause menu again (app 0.53.0)
		get_tree().root.set_input_as_handled()
		if _card_open():
			card_view.close()
		elif hud != null and hud.menu_open:
			hud.close_menu()
		else:
			_request_pause()
	elif event.is_action_pressed("tn_menu"):
		if hud != null:
			hud.toggle_menu()
	elif event.is_action_pressed("tn_items"):
		if hud != null:
			hud.toggle_items()
	elif event.is_action_pressed("tn_map"):
		if hud != null:
			hud.toggle_map()
	elif event.is_action_pressed("tn_a"):
		press_a()
	elif event.is_action_pressed("tn_b"):
		press_b()
	elif event.is_action_pressed("tn_debug_hurt") and OS.is_debug_build():
		engine.hp = minf(engine.hp, 3.0)
	elif event.is_action_pressed("tn_debug_jump") and OS.is_debug_build():
		var all := CHAPTERS.keys()
		var back: bool = event is InputEventKey and event.shift_pressed      # Shift+F6: backwards, so the newest chapters are near
		_dbg_chapter = posmod(_dbg_chapter + (-1 if back else 1), all.size())
		jump_to(all[_dbg_chapter])
	elif event.is_action_pressed("tn_debug_time") and OS.is_debug_build():
		clock.advance_hours(1.0)
		_update_sky(true)
	else:
		return false
	return true

func _request_pause() -> void:
	if _card_open():
		card_view.close()                  # Back / Pause first closes the card
		return
	if hosted and not kit_up:
		pause_requested.emit()

func _frozen() -> bool:
	return kit_up or discard or hud == null or area == null or hud.menu_open or _card_open()

## The mouse may steer the camera now (the game captures it on a PC).
func wants_mouse() -> bool:
	return not _frozen() and (mode in ["play", "transition", "squeeze", "gaze", "feed", "plate", "still", "prologue", "closeup"] or mode == "dialogue" and not hud.choosing())

# ---------------------------------------------------------------- the frame

func _process(delta: float) -> void:
	if area == null:
		return
	if _frozen():
		return
	delta = minf(delta, 0.1)
	_t += delta
	if mode == "play" and (not area.indoor or T.b("sun.run_indoors") or act2.runs_inside()) and not _night_is_held():
		clock.advance(delta)
	_run_pending(delta)
	match mode:
		"prologue": _tick_prologue(delta)
		"play": _tick_play(delta)
		"closeup": _tick_closeup(delta)
		"transition": _tick_transition(delta)
		"squeeze": act2.tick_squeeze(delta)
		"dying": _tick_dying(delta)
		"dialogue": _tick_dialogue(delta)
		"ending": _tick_ending(delta)
		"gaze": act2.gaze.tick(delta)
		"feed": act2.feed.tick(delta)
		"plate": act2.city.errands.plate.tick(delta)
		"still": act2.city.errands.tick_still(delta)
	act2.tick(delta)
	_tick_storm(delta)
	_tick_visuals(delta)
	_tick_ways()

## The story's night: on the night road, and from the house in the vines on, time does not pass by itself (the scenes
## say how late it is), so dawn cannot come and burn you while you read or wait. Once the story lets her go where she
## likes, the clock runs again.
func _night_is_held() -> bool:
	return (area.id == "night_road" or engine.has_flag("watch_shown") or act2.to_shop_with_him()) and not act2.time_runs()

func _after(seconds: float, fn: Callable) -> void:
	_pending.append([seconds, fn])

func _run_pending(delta: float) -> void:
	var keep: Array = []
	var due: Array = []
	for item in _pending:
		item[0] -= delta
		if item[0] <= 0.0:
			due.append(item[1])
		else:
			keep.append(item)
	_pending = keep
	for fn in due:
		if (fn as Callable).is_valid():                       # (she may have left the place, and they with it)
			(fn as Callable).call()

func _tick_visuals(delta: float) -> void:
	player.who.sneaking = engine.sneaking and _pose == "stand" or mode == "squeeze" and act2.ducking(player)
	if _reach_t > 0.0:
		_reach_t -= delta
		if _reach_t <= 0.0:
			player.who.reach("hand_r", null)
	# throb: the heartbeat pulse of the screen and the camera
	_throb = 0.0
	if _throb_t >= 0.0:
		_throb_t += delta
		var ln := T.f("ui.throb_s")
		var env := clampf(1.0 - _throb_t / ln, 0.0, 1.0)
		var beat := 0.5 + 0.5 * sin(_throb_t * 9.0 - PI * 0.5)
		_throb = env * (0.35 + 0.65 * beat)
		rig.pulse = 0.03 * env * beat
		if _throb_t >= ln:
			_throb_t = -1.0
			_throb = 0.0
			rig.pulse = 0.0
	var want_k: float = act2.want()                          # (she looks at what she wants: -1 = nothing to say)
	var gazing: bool = want_k >= 0.0
	_hunger = move_toward(_hunger, want_k if gazing else (1.0 if engine.has_flag("hungry") else 0.0), delta * 1.5)
	if _hunger > 0.01:
		_throb = maxf(_throb, _hunger * (0.4 + 0.25 * sin(_t * 7.0)))
		_hun_t -= delta
		if _hun_t <= 0.0 and not gazing:
			_hun_t = 0.8
			TSfx.play(self, "pulse", -10.0)
	var glare := engine.has_flag("senses") and not area.indoor
	look.sense = move_toward(look.sense, T.f("senses.see_k") if glare else 0.0, delta * 0.7)
	_lens("throb", _throb)
	_lens("hunger", _hunger)
	_lens("sense", look.sense)
	_lens("burn", _burn_amt)
	_lens("clock", fmod(_t, 100.0))
	player.who.burn(_burn_amt)
	hud.throb = _throb
	hud.burn = _burn_amt
	hud.clock_text = clock.hour_text()
	hud.wanted = act2.chosen() and act2.city.bite.wanted()
	hud.clock_sun = clock.intensity()
	hud.clock_moon = clock.moon_level()
	_update_sky()
	look.eye = player.position + Vector3(0, 2.5, 0) - Vector3(sin(rig.yaw), 0, cos(rig.yaw)) * 1.3
	var feet: Array = [player.position]
	for w in _npcs + [_follower]:
		if w != null and feet.size() < 4 and is_instance_valid(w) and w.visible and w.position.distance_squared_to(player.position) < 90.0:
			feet.append(w.position)
	look.stand(feet)
	look.tick(delta, _lamp_hand())
	extras.tick(delta)
	rig.tick(delta)
	for w in _npcs:                                        # nobody stands in the picture with his back to her
		if w.visible:
			w.who.visible = mode != "play" or _flat(w.position - rig.cam.position) > 0.62
	area.seen_from(rig.cam.position)

## Where the shopkeeper's oil lamp hangs (the light that walks with you on the night road).
func _lamp_hand() -> Vector3:
	if _follower != null and _follower.id == "owner":
		return _follower.who.bone("hand_l") + Vector3(0, -0.22, 0)
	return Vector3.INF

# ---------------------------------------------------------------- lying down and getting up

func _lie_down(at: String) -> void:
	_pose = "lying"
	player.who.frozen = false
	_pose_at = at
	var q: Array = area.spots.get(at + "_lie", area.spots.get(at, area.spawns.get(at)))
	player.put(q[0], q[1])
	player.collision_mask = 0
	player.who.walk_at(0.0)
	player.who.idle_clip = "LayToIdle"
	player.who.play("LayToIdle", 0.0)
	player.who.ap.seek(0.0, true)
	player.who.ap.speed_scale = 0.0
	player.who.frozen = true
	var f := player.ahead()                            # (on her back her feet point the way she looks)
	player.who.lie_on(player.global_position, -Vector2(f.x, f.z))

## Up on the edge of the bed (or the cot): behind a blink, so nothing slides.
func _sit_up() -> void:
	_pose = "sitting"
	player.who.lie_on(Vector3.INF)
	player.who.frozen = false
	var q: Array = area.spots.get(_pose_at + "_sit", area.spots.get(_pose_at + "_lie"))
	player.put(q[0], q[1])
	player.who.idle_clip = "Sitting_Idle_Loop"
	player.who.play("Sitting_Idle_Loop", 0.0)
	player.who.ap.speed_scale = 1.0

func _stand_up(spawn: String) -> void:
	_pose = "stand"
	player.who.lie_on(Vector3.INF)
	player.who.frozen = false
	player.collision_mask = Walker.L_WALL | Walker.L_PEOPLE
	for h in ["hand_l", "hand_r"]:
		player.who.reach(h, null, 0.2)
	player.who.idle_clip = "Idle_Loop"
	player.who.play("Idle_Loop", 0.0)
	player.who.ap.speed_scale = 1.0
	if area.spawns.has(spawn):                                   # a jump to a chapter from another room: _go_area places her
		player.put(area.spawns[spawn][0], area.spawns[spawn][1])

# ---------------------------------------------------------------- prologue (story bible section 10)

func _set_pro(s: String) -> void:
	_pro = s
	_pt = 0.0

func _tick_prologue(delta: float) -> void:
	_pt += delta
	var P := "prologue."
	hud.a_active = false
	var lids := 0.0
	var blur := 0.0
	match _pro:
		"black":
			hud.fade = 1.0
			lids = 1.0
			blur = 1.0
			_heartbeat(delta)
			if _pt >= T.f(P + "black_s"):
				_set_pro("fade_in")
				hud.fade = 0.0
		"fade_in":
			var ln := T.f(P + "fade_in_s")
			var k := clampf(_pt / ln, 0.0, 1.0)
			# the eyes open, close once more, and open
			lids = clampf(1.0 - k * 2.4, 0.0, 1.0) if k < 0.38 else maxf(0.0, 0.75 * (1.0 - absf(k - 0.52) / 0.14))
			lids = maxf(lids, 0.22 * (1.0 - k))
			blur = 1.0 - k * 0.55
			hud.fade = 0.0
			_heartbeat(delta)
			if _pt >= ln * 0.5 and not _pro_flag.has("thirsty"):
				_pro_flag["thirsty"] = true
				hud.say(Text.INNER["thirsty"])
			if _pt >= ln:
				_set_pro("thirsty")
		"thirsty":
			_heartbeat(delta)
			blur = 0.45 * (0.7 + 0.3 * sin(_t * 1.9))
			if _pt >= 1.0 and not _pro_flag.has("achy"):
				_pro_flag["achy"] = true
				hud.say(Text.INNER["achy"])
			if _pt >= T.f(P + "thirsty_s"):
				hud.reveal("a")
				hud.reveal("mission")
				_set_pro("wait_sit")
		"wait_sit":
			_heartbeat(delta)
			blur = 0.35 * (0.7 + 0.3 * sin(_t * 1.9))
			lids = maxf(0.0, 0.8 * (1.0 - absf(fmod(_t, 5.2) - 0.16) / 0.13))
			hud.a_label = "sit"
			hud.a_active = true
		"sit":
			var sit_s := T.f(P + "sit_s")
			var k2 := _pt / sit_s
			lids = clampf(1.0 - absf(k2 - 0.24) / 0.20, 0.0, 1.0)
			blur = maxf(0.0, 0.5 - _pt * 0.25)
			if k2 >= 0.24 and _pose == "lying":
				_sit_up()
				player.who.touch_self("brow", 0.7)
			if _pt >= 0.6 and not _pro_flag.has("sick"):
				_pro_flag["sick"] = true
				hud.say(Text.INNER["sick"])
			if _pt >= sit_s + T.f(P + "sit_gap_s"):
				player.who.reach("hand_r", null, 0.6)
				_set_pro("wait_wipe")
		"wait_wipe":
			hud.a_label = "wipe"
			hud.a_active = true
		"wipe":
			var wipe_s := T.f(P + "wipe_s")
			var k3 := clampf(_pt / wipe_s, 0.0, 1.0)
			# she rubs her eyes, wipes down her cheek, and then the hand finds her neck
			player.who.touch_self("eyes" if k3 < 0.58 and fmod(_pt, 0.52) < 0.26 else ("eyes2" if k3 < 0.58 else ("cheek" if k3 < 0.76 else "neck")), 0.4)
			if _pt >= wipe_s:
				_set_pro("felt")
		"felt":
			if not _pro_flag.has("felt"):
				_pro_flag["felt"] = true
				_throb_t = 0.0
				rig.shake = 0.6
				TSfx.play(self, "pulse", -4.0)
				player.who.reach("hand_r", player.global_transform.affine_inverse() * player.who.on_body("neck_01", Vector3(-0.05, 1.45, 0.24)), 0.2)      # it flinches away
				hud.say(Text.INNER["ouch"])
			if _pt >= 1.0 and not _pro_flag.has("again"):
				_pro_flag["again"] = true
				player.who.touch_self("neck", 0.6)
			if _pt >= T.f(P + "felt_s"):
				_set_pro("unlock")
		"unlock":
			if not _pro_flag.has("need"):
				_pro_flag["need"] = true
				hud.say(Text.INNER["need_mirror"])
			if _pt >= T.f(P + "unlock_gap_s"):
				_prologue_done()
	_lens("lids", lids)
	_lens("blur", blur)

func _heartbeat(delta: float) -> void:
	_beat_t -= delta
	if _beat_t <= 0.0:
		_beat_t = T.f("prologue.heartbeat_interval_s")
		TSfx.play(self, "heartbeat", -8.0)

func _prologue_done() -> void:
	_stand_up("bedside")
	rig.snap(player.yaw)
	engine.dpad = true
	engine.set_flag("control")
	hud.reveal("dpad")
	hud.say(Text.INNER[{"keys": "hint_move_keys", "gamepad": "hint_move_pad"}.get(hud.hands(), "hint_move")])
	engine.set_mission("mirror")
	_set_pro("done")
	mode = "play"
	_lens("lids", 0.0)
	_lens("blur", 0.0)
	_apply_item_state()

## An inner line said a little later, only if the player is still just walking about.
func _say_thought(key: String) -> void:
	if mode == "play":
		hud.say(Text.INNER[key])

## The thoughts after the mirror: what happened, can't remember, figure it out; then the pockets can be checked.
func _think_after_mirror() -> void:
	if engine.has_flag("thought_started"):
		return
	engine.set_flag("thought_started")
	var g := T.f("prologue.thought_gap_s")
	_after(0.6, _say_thought.bind("what_happened"))
	_after(0.6 + g, _say_thought.bind("cant_remember"))
	_after(0.6 + g * 2.0, _say_thought.bind("figure_out"))
	_after(0.6 + g * 2.0 + 2.2, _thoughts_done)

func _thoughts_done() -> void:
	engine.set_flag("thought")

func _prologue_a() -> void:
	match _pro:
		"wait_sit":
			TSfx.play(self, "whoosh", -6.0)
			_set_pro("sit")
			hud.a_label = ""
		"wait_wipe":
			TSfx.play(self, "breath", -4.0)
			_set_pro("wipe")
			hud.a_label = ""

# ---------------------------------------------------------------- free play

## Says how the view is turned, again and again until the player has done it once (owner 2026-12-28: "How do you turn the camera?").
var _look_known := Prefs.flag("looked") or Prefs.test_level >= 0
var _look_t := 0.0
func _tell_how_to_look(dt: float) -> void:
	if _look_known:
		return
	if rig.turned > 0.8:
		_look_known = true
		Prefs.put("looked", true)
		return
	_look_t += dt
	if _look_t > 4.0 and not hud.caption_busy():
		_look_t = -16.0
		hud.say(hud.look_words(), "hint", "", 7.0)

func _tick_play(delta: float) -> void:
	_tell_how_to_look(delta)
	var d := _input_dir()
	# until you have seen yourself in the mirror you ache: slower, with a limp
	var hobbling := not engine.has_flag("mirror")
	player.who.hobble = move_toward(player.who.hobble, 1.0 if hobbling else 0.0, delta * 1.5)
	var run := 0.0 if hobbling or engine.sneaking else _run_want()
	var want := engine.speed(run) * (T.f("prologue.hobble_speed_mult") if hobbling else 1.0) * smoothstep(0.08, 0.7, d.length())
	_walk(rig.to_world(d), want, delta)
	engine.pos = Vector2(player.position.x, player.position.z)
	engine.below = area.below(player.position)
	engine.yaw = player.yaw
	var exposed := not engine.has_flag("scarf")
	for n in _npcs:
		if n.visible:
			n.tick(delta, player, exposed)
	engine.day = maxi(engine.day, int(clock.day))        # past midnight the sun is one level worse (bible section 8)
	_tick_follower(delta)
	_tick_senses(delta)
	# sun (introduced once it burns: the bars appear out of doors from then on)
	if _sun_hurts() and not engine.show_bars and not area.indoor:
		engine.show_bars = true
		hud.reveal("bars")
	var intensity := clock.intensity()
	_shade_t -= delta
	if _shade_t <= 0.0:
		_shade_t = 0.12
		_shaded = area.in_shade(player.position, sun_dir())
	var in_sun := not _shaded
	_sun_mix = move_toward(_sun_mix, 1.0 if in_sun and not area.indoor else 0.0, 4.0 * delta)
	if not _sun_hurts():
		if in_sun and intensity > 0.0 and not area.indoor and engine.path == "":
			_sun_remark()
		in_sun = false
	var burning := in_sun and intensity > 0.0
	_burn_amt = move_toward(_burn_amt, (0.35 + 0.25 * sin(_t * 9.0)) * (0.5 + 0.5 * minf(1.0, engine.sun_dps())) if burning else 0.0, delta * 2.0)
	if burning:
		_burn_snd_t -= delta
		if _burn_snd_t <= 0.0:
			_burn_snd_t = T.f("sun.burn_sound_interval_s")
			TSfx.play(self, "burn", -8.0)
		if not engine.burned_this_visit:
			engine.burned_this_visit = true
			if not engine.has_flag("sun_said"):
				engine.set_flag("sun_said")
				hud.say(Text.INNER["sun_first"])
				_add_journal("sun")
	elif engine.burned_this_visit and not engine.has_flag("shade_said") and _shaded:
		engine.set_flag("shade_said")
		hud.say(Text.INNER["shade_first"])
	if engine.tick_health(delta, in_sun, intensity):
		_start_dying()
		return
	# triggers
	var trig := area.trigger_at(player.position)
	if trig == "alley" and not engine.has_flag("alley"):
		_enter_alley()
	elif trig.begins_with("sense") and not engine.has_flag(trig):
		_sense_beat(trig)
	elif trig in ["walk1", "walk2", "walk3", "gate", "branch", "house"] and not engine.has_flag(trig):
		_road_beat(trig)
	elif trig != "":
		act2.trigger(trig)
	if mode != "play":
		return
	_update_marks()
	# what A would do
	_cand = _nearest_interact()
	hud.a_label = str(_cand.get("verb", ""))
	hud.a_active = not _cand.is_empty()
	hud.prompt_at = _prompt_point(_cand)
	_glances()

## Her feet: she turns into the way she is pushed and takes a moment to get going.
func _walk(dir: Vector3, want: float, delta: float) -> void:
	if want < 0.05:
		_vel = move_toward(_vel, 0.0, T.f("player.accel") * 1.6 * delta)
	else:
		_vel = move_toward(_vel, want, T.f("player.accel") * delta)
		_dir = dir
		player.face_dir(dir, delta, T.f("player.turn_speed"))
	if _vel > 0.03:
		# (she walks where she looks once she has turned: no skating sideways)
		var fwd := player.ahead().slerp(_dir, 0.65) if player.ahead().dot(_dir) > -0.95 else _dir
		player.step(fwd.normalized() * _vel, delta)
		player.who.walk_at(player.speed if player.speed > 0.15 else 0.0)
	else:
		player.stop()

var _vel := 0.0
var _dir := Vector3.FORWARD

func halt() -> void:
	_vel = 0.0
	if player != null:
		player.stop()

func _her_step() -> void:
	if not mode in ["play", "transition", "squeeze"]:
		return
	TSfx.play(self, area.step_sound(player.position), T.f("player.sneak_step_volume_db") if engine.sneaking else T.f("player.step_volume_db") + (3.0 if _vel > 3.2 else 0.0), randf_range(0.93, 1.07))

## She looks at whatever she could touch, or at who is near.
func _glances() -> void:
	if not _cand.is_empty() and _cand.has("mark"):
		player.who.look(_cand.mark)
	elif _cand.has("npc"):
		player.who.look(_cand.npc.who.head())
	elif _vel < 0.2:
		player.who.look(player.position + Vector3(0, 1.5, 0) + rig.ahead() * 4.0)
	else:
		player.who.look(Vector3.INF)

func _prompt_point(c: Dictionary) -> Vector3:
	if c.is_empty() or c.id == "pockets":
		return Vector3.INF
	if c.has("npc"):
		return c.npc.position + Vector3(0, 1.30, 0)
	if c.id == "grab_follower":
		return _follower.position + Vector3(0, 1.30, 0)
	return c.mark

## On day 1 the light is only too bright (owner 2026-11-03): it burns from the cigar shop errand on.
func _sun_hurts() -> bool:
	return engine.has_flag("matches_shown") and engine.sun_dps() > 0.0

func _sun_remark() -> void:
	if not engine.has_flag("bright_said") and not engine.has_flag("bar_scene"):
		engine.set_flag("bright_said")
		hud.say(Text.INNER["sun_bright"])
	elif engine.has_flag("bar_scene") and not engine.has_flag("hot_said") and not hud.caption_busy():
		engine.set_flag("hot_said")
		hud.say(Text.INNER["sun_hot"])

func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()

func _nearest_interact() -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	var fwd := player.ahead()
	for it in area.interacts + area.extra:
		var iid: String = it["id"]
		var d := _flat(player.position - it["pos"])                  # (first, because it costs nothing: the city has two hundred things)
		if d > float(it["r"]) or not area.same_floor(player.position, it["pos"]):
			continue
		if iid == "scarf" and (engine.has_flag("scarf") or not engine.has_flag("witness_home")):
			continue
		if iid == "matches" and (not engine.has_flag("matches_home") or engine.has_item("matches")) or act2.hidden(iid):
			continue
		if iid != "mirror" and not engine.has_flag("mirror"):       # until she has seen herself nothing else matters (owner 2026-12-27)
			continue
		var to: Vector3 = it["mark"] - player.position
		to.y = 0.0
		var score := d - (0.45 * fwd.dot(to.normalized()) if to.length() > 0.15 else 0.0) - (0.5 if iid in _marked else 0.0)
		if score < best_d:
			best = it
			best_d = score
			if iid == "coat" and _coat_ticking():
				best = it.duplicate()
				best["verb"] = "grab_coat"
	for n in _npcs:
		if n.id == "" or not engine.has_flag("mirror") or act2.mute(n) or not area.same_floor(player.position, n.position):
			continue
		var reach := T.f("interact.talk_m") + (1.0 if n.id == "tavernkeep" else 0.0)
		var d2 := _flat(player.position - n.position)
		var s2 := d2 - 0.45 * fwd.dot((n.position - player.position).normalized()) - 0.3
		if d2 <= reach and s2 < best_d:
			best = {"id": "npc:" + n.id, "verb": "talk", "npc": n}
			best_d = s2
	if _fol_state in ["mouth", "frozen"] and _follower != null and _flat(player.position - _follower.position) <= T.f("follower.grab_m"):
		best = {"id": "grab_follower", "verb": "grab"}
	if best.is_empty() and _fol_state == "companion" and engine.with_her == "witness" and _flat(player.position - _follower.position) <= T.f("interact.talk_m") \
			and fwd.dot((_follower.position - player.position).normalized()) > 0.5:      # she has turned round to him
		best = {"id": "npc:witness", "verb": "talk", "npc": _follower}
	# nothing to examine here: after the mirror's thoughts, A checks your pockets (once)
	if best.is_empty() and engine.has_flag("thought") and not engine.has_flag("pockets") and area.indoor:
		best = {"id": "pockets", "verb": "pockets"}
	if best.has("npc") and act2.chosen():
		var bite: String = act2.city.bite.verb(best.npc)            # from behind, on the other road (turned2_bite.gd)
		if bite != "":
			best["verb"] = bite
	var other: String = act2.verb_for(best.get("id", ""))
	if other != "":
		best = best.duplicate()
		best["verb"] = other
	return best

func press_a() -> void:
	if _card_open():
		card_view.close()
		return
	if _frozen():
		return
	match mode:
		"prologue":
			_prologue_a()
		"closeup":
			if _cu == "hold" and _cu_t >= T.f("prologue.closeup_min_s"):
				_cu = "out"
				_cu_t = 0.0
		"play":
			if not _cand.is_empty():
				_interact(_cand)
		"dialogue":
			_dialogue_a()
		"gaze":
			act2.gaze.press()
		"feed":
			act2.feed.press()
		"plate":
			act2.city.errands.plate.press()
		"still":
			act2.city.errands.still_over()
		"ending":
			if _ending > 1.6:
				_ending_over()

func press_b() -> void:
	if _card_open():
		card_view.close()
		return
	if mode == "plate" and not _frozen():
		act2.city.errands.plate.stop()
		return
	if _frozen() or mode != "play" or not engine.has_button("b"):
		return
	var on: bool = engine.toggle_sneak()
	TSfx.play(self, "whoosh", -10.0, 0.8 if on else 1.2)
	hud.say(Text.INNER["sneak_on"] if on else Text.INNER["sneak_off"], "inner", "", 1.2)

## Her hand goes out to the thing.
func _touch(iid: String) -> void:
	var it := area.interact(iid)
	if it.is_empty():
		return
	player.face(it.mark)
	var p: Vector3 = player.global_transform.affine_inverse() * (it.mark as Vector3)
	if p.length() < 1.75 and p.z > 0.1:
		player.who.reach("hand_r", p.limit_length(1.5) if p.y > 0.4 else Vector3(p.x, 0.6, p.z), T.f("interact.reach_s"))
		_reach_t = 0.95

func _interact(c: Dictionary) -> void:
	var iid: String = c["id"]
	if iid.begins_with("npc:"):
		if str(c.get("verb", "")).begins_with("feed") and c["npc"].has_meta("pid"):
			act2.city.bite.begin(c["npc"])
			return
		_talk(c["npc"])
		return
	halt()
	_touch(iid)
	if act2.interact(iid):
		return
	match iid:
		"towel", "calendar":
			_clue(iid)
		"coat":
			start_dialogue("coat_grab" if _coat_ticking() else "coat")
		"pockets":
			engine.set_flag("pockets")
			TSfx.play(self, "cloth", -6.0)
			hud.say(Text.INNER["pockets_empty"])
			_add_journal("pockets")
			# (the mission stays "figure out what happened": the coat and the towel are marked)
		"mirror":
			_open_mirror()
		"wardrobe":
			if engine.has_flag("house_reached"):           # (on the first morning there is nothing to choose: her words are in Text.LOOKS)
				start_dialogue("wardrobe")
			else:
				hud.say(Text.LOOKS["wardrobe"])
		"scarf":
			engine.set_flag("scarf")
			_make_her()
			TSfx.play(self, "cloth", -4.0)
			hud.say(Text.INNER["scarf"])
			_home_mission()
			_apply_item_state()
		"front_door":
			if not engine.has_flag("mirror"):
				hud.say(Text.INNER["door_first"])
			elif not engine.journal.has("coat"):
				hud.say(Text.INNER["door_coat"])
			elif not engine.has_item("note"):
				hud.say(Text.INNER["door_note"])
			elif engine.has_item("garlic"):
				hud.say(Text.INNER["garlic_first"])
			else:
				TSfx.play(self, "door", -4.0)
				_go_area("street", "from_house", true)
		"house_door":
			if engine.has_flag("followed") and not engine.has_flag("witness_met"):
				hud.say(Text.INNER["door_followed"], "inner", "", 6.0)
				if engine.mission != "follower":
					engine.set_mission("follower")
				engine.set_flag("fol_h3")                # the hint about the lane is in the line itself
			else:
				TSfx.play(self, "door", -4.0)
				if engine.has_flag("witness_met") and not engine.has_flag("witness_home"):
					# home with the man from the bar: he waits in the hall, the coat is ticking upstairs
					engine.set_flag("witness_home")
					engine.set_flag("matches_home")
					_home_mission()
				_go_area("house", "from_street", false)
		"grab_follower":
			_fol_state = "caught"
			player.face(_follower.position)
			_follower.face(player.position)
			_follower.stop()
			_follower.who.look(player.who.head())
			player.who.reach("hand_r", Vector3(-0.06, 1.28, 0.62), 0.25)
			_reach_t = 1.6
			start_dialogue("follower_grab")
		"bar_door":
			if engine.has_flag("bar_thrown"):
				TSfx.play(self, "locked", -8.0)
				hud.say(Text.INNER["bar_locked"])
			else:
				TSfx.play(self, "door", -4.0)
				# (until 2026-11-03 the day jumped to dusk here when the pub was entered by day; the owner now
				# wants the walk there in bright daylight, so it is open whenever you come)
				_go_area("bar", "from_street", true)
		"matches":
			engine.add_item("matches")
			TSfx.play(self, "pickup", -4.0)
			hud.reveal("menu")
			hud.say(Text.INNER["matches_take"])
			_add_journal("matches")
			_home_mission()
			_apply_item_state()
		"cigar_door":
			TSfx.play(self, "door", -4.0)
			_go_area("cigar_shop", "from_harbor", true)
		"cigar_exit":
			TSfx.play(self, "door", -4.0)
			_go_area("harbor", "from_shop", true)
		"bakery_door":
			TSfx.play(self, "door", -4.0)
			_go_area("bakery", "from_street", true)
		"bakery_exit":
			TSfx.play(self, "door", -4.0)
			_go_area("street", "from_bakery", true)
		"bar_exit":
			TSfx.play(self, "door", -4.0)
			_go_area("street", "from_bar", true)
		"cellar_door":
			TSfx.play(self, "locked", -8.0)
			hud.say(Text.INNER["cellar_locked"])
			_add_journal("cellar")
		"alley_door":
			TSfx.play(self, "locked", -8.0)
			hud.say(Text.INNER["locked_end"])
		_:
			if Text.LOOKS.has(iid):
				hud.say(Text.LOOKS[iid], "inner", "", maxf(3.0, float(Text.LOOKS[iid].length()) * 0.055))
				if iid == "piano":
					TSfx.play(self, "piano", -6.0)

func _clue(id: String) -> void:
	TSfx.play(self, "page" if id == "calendar" else "cloth", -4.0)
	hud.say(Text.CLUES[id]["say"], "inner", "", maxf(3.4, float(Text.CLUES[id]["say"].length()) * 0.055))
	if _add_journal(id):
		stat_event.emit("clue")

## Adds a Journal entry; the Menu button appears with the first one.
func _add_journal(id: String) -> bool:
	var added: bool = engine.add_journal(id)
	if added:
		hud.reveal("menu")
		hud.note_added()
		_apply_item_state()
	return added

func _talk(n: Walker) -> void:
	halt()
	player.face(n.position)
	if act2.talk(n):
		return
	if n.id == "witness":
		_talk_witness(n)
		return
	if n.id == "shopkeeper" and engine.has_flag("storeroom_scene") and not engine.has_flag("watch_shown"):
		n.talk_to(player.position)
		start_dialogue("watch_show")
		return
	var lines: Dictionary = Text.NPC_LINES.get(n.id, {})
	var line: String = str(lines.get("all", lines.get("covered" if engine.has_flag("scarf") else "exposed", "")))
	n.talk_to(player.position)
	hud.say(line, "speech", Text.SPEAKERS.get(n.id, ""))
	if n.knows >= 2 and n.clue != "":
		_add_journal(n.clue)

func _coat_ticking() -> bool:
	return engine.has_flag("witness_home") and not engine.has_flag("watch_found")

## The witness at your house: he waits until you have seen the coat again and have the matches.
func _talk_witness(n: Walker) -> void:
	n.talk_to(player.position)
	if engine.has_flag("witness_home") and not engine.has_flag("matches_shown"):
		if engine.has_item("matches") and engine.has_flag("watch_found") and engine.has_flag("scarf"):
			start_dialogue("witness_matches")
		else:
			hud.say(Text.INNER["wit_wait"])
	else:
		hud.say(Text.NPC_LINES["witness"]["all"], "speech", Text.SPEAKERS["witness"])

# ---------------------------------------------------------------- dialogue scenes

## Starts a scene from turned2_dialogues.json (only from free play). The player and the clock
## stand still until it ends; false if it cannot start.
var _dlg_id := ""                  # the scene that is being said; `dlg` has already forgotten it when after_scene() needs it
func start_dialogue(id: String) -> bool:
	if mode != "play":
		return false
	dlg.engine = engine
	dlg.clock = clock
	_dlg_journal = engine.journal.size()
	_dlg_items = engine.items.size()
	_dlg_area = ""
	if not dlg.start(id):
		return false
	mode = "dialogue"
	_dlg_id = id
	halt()
	act2.before_scene(id)
	_dlg_dir_prev = 0
	_dlg_who = "-"
	hud.prompt_at = Vector3.INF
	hud.clear_caption()
	_after_dialogue_step()
	return true

## Who is speaking, as a figure in the world (null = a thought, or nobody here).
func speaker(id: String) -> Walker:
	if id == "you" or id == "":
		return player
	if id == "hunter":                                    # the wounded man, once he has said what he is
		id = "wounded"
	var other: Walker = null                              # (two of a kind: the one who is there now)
	for n in _npcs:
		if n.id == id:
			if n.visible:
				return n
			other = n
	if other != null:
		return other
	if _follower != null and (_follower.id == id or (id == "shopkeeper" and _follower.id == "owner") or (id == "witness" and _follower.id == "follower")):
		return _follower
	return null

## The one she is talking with in this scene.
func partner() -> Walker:
	for id in ["healer", "clerk", "thin", "grey", "soldier", "lamplighter", "oldman", "wounded", "silver", "hurt", "parasol", "witness", "tavernkeep", "shopkeeper",
			"grinder", "flowers", "boy", "thief", "dealer", "cabman", "bench_man", "toymaker", "photographer", "mourner", "manager", "docker", "watchman"]:
		for n in dlg.scenes.get(dlg.scene_id, {}).get("nodes", {}).values():
			if n is Dictionary and str(n.get("speaker", "")) == id:
				var w := speaker(id)
				if w != null and (id != "witness" or speaker("shopkeeper") == null or str(dlg.view().get("speaker", "")) == "witness"):
					return w
	return null

## Points people and the camera at whoever speaks now.
func _stage(cut: bool) -> void:
	var v := dlg.view()
	var spk := str(v.get("speaker", ""))
	var key := spk + ("?" if str(v.get("kind", "")) == "choice" else "")
	var changed := key != _dlg_who
	_dlg_who = key
	var w := speaker(spk)
	var p := partner()
	if spk != "" and w != null and w != player:
		p = w
	if p != null:
		if _pose == "stand":
			player.face(p.position)
			player.who.look(p.who.head())
		if not p.seated:
			p.face(player.position)
		p.who.look(player.who.head())
	for n in _npcs + [_follower, player]:
		if n == null or n.seated or (n == player and _pose != "stand"):
			continue
		var talking: bool = n == w and spk != ""
		n.who.idle_clip = "Idle_Talking_Loop" if talking else (n._own if n._own != "" else "Idle_Loop")
		n.who.walk_at(0.0)
	var own: bool = act2.picture != ""
	if not act2.shot(dlg.scene_id, dlg.node_id, spk) and (changed or cut or own):
		rig.shot(spk, w, p)

func _tick_dialogue(delta: float) -> void:
	var with := partner()
	for n in _npcs:
		if n != with and n.visible:
			n.tick(delta, player, not engine.has_flag("scarf"))
	# up / down move the highlight on a choice (an edge, so a held arrow moves one step)
	var dy := Input.get_axis("tn_up", "tn_down") + test_dir.y
	var sy := 0 if absf(dy) < 0.5 else int(signf(dy))
	if sy != 0 and sy != _dlg_dir_prev:
		dlg.move(sy)
		hud.show_dialogue(dlg.view())
	_dlg_dir_prev = sy
	var v := dlg.view()
	hud.a_label = "choose" if str(v.get("kind", "")) == "choice" and hud.dialogue_typed() else "continue"
	hud.a_active = true

func _dialogue_a() -> void:
	if not dlg.active:
		return
	if not hud.dialogue_typed():
		hud.dialogue_skip()           # the first A shows the whole line, the next one goes on
		return
	dlg.advance()
	_after_dialogue_step()

func _on_dialogue_option(i: int) -> void:
	if mode != "dialogue" or not dlg.active:
		return
	if not hud.dialogue_typed():
		hud.dialogue_skip()
		return
	dlg.choose(i)
	_after_dialogue_step()

## After a scene moved on: the effects meant for the world, new Journal lines and items, the end.
func _after_dialogue_step() -> void:
	for e in dlg.take_events():
		var s := str(e)
		if s.begins_with("hour:"):
			_dlg_hour = s.substr(5).to_float()
		elif s.begins_with("sfx:"):
			TSfx.play(self, s.substr(4), -6.0)
		elif s.begins_with("area:"):
			_dlg_area = s.substr(5).replace("here:", str(area.id) + ":")
			_begin_load(_dlg_area.get_slice(":", 0))       # the next place gets built while they talk
		elif s.begins_with("hold:"):
			_dlg_hold = s.substr(5).to_float()
		elif s.begins_with("hurt:"):
			engine.hp = maxf(1.0, engine.hp * (1.0 - s.substr(5).to_float()))
		elif s == "throb":
			_throb_t = 0.0
		elif s.begins_with("hunger:"):
			if s.substr(7).to_float() > 0.0:
				engine.set_flag("hungry")
			else:
				engine.clear_flag("hungry")
		elif s == "to_be_continued":
			_ending = 0.0
		elif s.begins_with("card:"):
			show_card(s.substr(5))
		elif s.begins_with("stage:"):
			act2.stage(s.substr(6))
		elif s.begins_with("quest:") or s.begins_with("found:"):
			act2.city.noted()
		elif s == "cot:wake":
			_sit_up()
			player.who.touch_self("neck", 0.7)                              # her hand to her neck
			_after(2.6, player.who.reach.bind("hand_r", null, 0.6))
	if engine.journal.size() > _dlg_journal:
		hud.reveal("menu")
		hud.note_added()
		_apply_item_state()
	if engine.items.size() > _dlg_items:
		hud.reveal("menu")
		TSfx.play(self, "pickup", -4.0)
	_dlg_journal = engine.journal.size()
	_dlg_items = engine.items.size()
	extras.on_dialogue(dlg.scene_id, dlg.node_id if dlg.active else "")
	if dlg.active:
		hud.show_dialogue(dlg.view())
		_stage(false)
		return
	hud.hide_dialogue()
	hud.a_label = ""
	if _pose != "stand" and _dlg_area == "" and not act2.keeps_pose():
		_stand_up("storeroom")              # off the cot
	for n in _npcs + [_follower]:
		if n != null and not n.seated:
			n.quiet()
	player.who.idle_clip = "Idle_Loop"
	player.who.look(Vector3.INF)
	mode = "play"
	rig.free_look()
	if engine.has_flag("witness_met") and not engine.has_flag("witness_home") and area.id == "street" and _fol_state != "companion":
		_walk_home_with_witness()                 # (scene 3: he walks home with you, then waits in your hall)
	if _fol_state == "leader" or _fol_state == "behind":
		_follower.who.idle_clip = "Idle_Lantern_Loop"
	_home_mission()
	act2.after_scene(_dlg_id)
	if _ending >= 0.0:
		_begin_ending()
		return
	var hour_to := _dlg_hour
	_dlg_hour = -1.0
	if _dlg_area != "":
		var parts := _dlg_area.split(":")
		_dlg_area = ""
		if area.id == parts[0] and parts.size() > 1 and parts[1] in ["in_park", "out_park"]:
			act2._through(parts[1])         # through the bent rail: the same street, no fade
			return
		_go_area(parts[0], parts[1] if parts.size() > 1 else "", true)
		if hour_to >= 0.0:
			_tr_hour = hour_to              # the clock jumps while the screen is black
		_tr_hold = _dlg_hold
		_dlg_hold = 0.0
	elif hour_to >= 0.0:
		clock.skip_to(hour_to)

# ---------------------------------------------------------------- the man who follows you (scene 3)
# He steps out of the bar and runs, then keeps a fixed distance behind you along your own trail,
# so his footsteps start, slow down and stop exactly when yours do. If you wait round the corner of
# the side lane he comes to the corner and A grabs him. In the open he keeps away.

func _make_follower(at: Vector3, id: String = "follower", glb: String = "witness") -> void:
	if _follower != null:
		_follower.queue_free()
	_follower = Walker.new()
	_follower.set_up(glb, level, mats, area, false)
	_follower.id = id
	_follower.knows = 2
	add_child(_follower)
	at.y = area.ground(at)
	_follower.put(at, 0.0)
	_follower.face(player.position)
	_follower.who.stepped.connect(_fol_stepped)
	_fol_stuck = 0.0
	_fol_detour = 0.0

func _fol_stepped() -> void:
	if _follower == null:
		return
	_fol_steps += 1
	if _fol_quiet:
		return
	var far := clampf(_flat(player.position - _follower.position) / 1.9, 0.0, 12.0)
	TSfx.play(self, area.step_sound(_follower.position), T.f("player.step_volume_db") + 2.0 - far, 0.85)

func _follower_begin() -> void:
	if area.id != "street" or engine.has_flag("followed") or mode != "play":
		return
	engine.set_flag("followed")
	TSfx.play(self, "door", -8.0)
	_make_follower(area.spawns["from_bar"][0] + Vector3(0, 0, -0.5))
	_fol_state = "exit"
	_fol_steps = 0
	hud.say(Text.INNER["fol_door"])

func _fol_begin_tail() -> void:
	_fol_trail = [_follower.position, player.position]
	_fol_state = "tail"
	_fol_last_pp = player.position

func _fol_record() -> void:
	if _fol_trail.is_empty() or _flat(player.position - _fol_trail.back()) > 0.2:
		_fol_trail.append(player.position)
		if _fol_trail.size() > 300:
			_fol_trail = _fol_trail.slice(100)

## The point on your trail `lag` metres behind you.
func _fol_target(lag: float) -> Vector3:
	var acc := 0.0
	var prev: Vector3 = player.position
	var i := _fol_trail.size() - 1
	while i >= 0:
		var pt: Vector3 = _fol_trail[i]
		var seg := _flat(prev - pt)
		if acc + seg >= lag:
			return prev.lerp(pt, (lag - acc) / maxf(seg, 0.001))
		acc += seg
		prev = pt
		i -= 1
	return _fol_trail[0] if not _fol_trail.is_empty() else player.position

func _in_lane() -> bool:
	return area.trigger_at(player.position) == "lane" and player.position.z < T.f("follower.lane_inside_z")

## The shopkeeper on the night road: the person you walk with, with his oil lamp.
func _make_owner(at: Vector3) -> void:
	_make_follower(at, "owner", "owner")
	_follower.who.idle_clip = "Idle_Lantern_Loop"
	_follower.who.walk_clip = "Walk_Loop"
	extras.lamp_for(_follower)

## Metres along the road's path of the point nearest to `p`.
func _road_s(p: Vector3) -> float:
	var pts: PackedVector3Array = area.paths["road"]
	var best_s := 0.0
	var best_d := INF
	var acc := 0.0
	for i in pts.size() - 1:
		var seg := pts[i + 1] - pts[i]
		var t := clampf((p - pts[i]).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
		var q := pts[i] + seg * t
		if p.distance_to(q) < best_d:
			best_d = p.distance_to(q)
			best_s = acc + seg.length() * t
		acc += seg.length()
	return best_s

func _road_point(s: float) -> Vector3:
	var pts: PackedVector3Array = area.paths["road"]
	var acc := 0.0
	for i in pts.size() - 1:
		var ln := pts[i].distance_to(pts[i + 1])
		if s <= acc + ln:
			return pts[i].lerp(pts[i + 1], (s - acc) / maxf(ln, 0.001))
		acc += ln
	return pts[pts.size() - 1]

## The beats along the night road: the priest (told by the shopkeeper), the senses, the gate, the branch.
func _road_beat(id: String) -> void:
	engine.set_flag(id)
	match id:
		"walk1":
			act2.things()                                   # (the gate of the old road is shut behind them)
			start_dialogue("road_priest")
		"walk2":
			hud.say(Text.INNER["road_sens2"])
		"walk3":
			hud.say(Text.INNER["road_sens3"])
		"gate":
			hud.say(Text.INNER["road_gate"])
		"branch":
			if _follower != null:
				var q: Array = area.spots["branch"]
				_follower.put(q[0] + Vector3(0, area.ground(q[0]), 0), q[1])    # under the branch, on the path
			start_dialogue("branch_arm")
		"house":
			hud.say(Text.INNER["road_house"])

func _fol_mouth() -> Vector3:
	return area.spots["lane_mouth"][0]

## Walks the man towards `p` (sliding along walls, stepping round what is in the way).
func _fol_move_to(p: Vector3, speed: float, delta: float, quiet: bool = false) -> void:
	_fol_quiet = quiet
	var d := p - _follower.position
	d.y = 0.0
	if d.length() <= 0.10:
		_follower.stop()
		_follower.face(player.position, delta, 4.0)
		return
	var dir := d.normalized()
	if _fol_detour > 0.0:
		_fol_detour -= delta
		dir = dir.rotated(Vector3.UP, _fol_side * 1.2)
	var want := minf(d.length(), speed * delta)
	_follower.face_dir(dir, delta, 9.0)
	var gone := _follower.step(dir * want / delta, delta)
	_follower.who.walk_at(gone / delta if gone > want * 0.2 else 0.0)
	if gone < want * 0.35:
		_fol_stuck += delta
		if _fol_stuck > 0.3 and _fol_detour <= 0.0:
			_fol_side = -_fol_side
			_fol_detour = 0.55
		if _fol_stuck > 2.4:
			_fol_stuck = 0.0
			# caught on a corner: on along your own trail, which is free
			var best := _follower.position
			for q in _fol_trail:
				if _flat(q - _follower.position) < 2.6 and _flat(q - p) < _flat(best - p):
					best = q
			_follower.position = best
	else:
		_fol_stuck = maxf(0.0, _fol_stuck - delta * 0.6)

## Who walks with you steps aside when you come into them (nobody blocks a lane or stands inside you).
func _give_way(delta: float) -> void:
	var d := _follower.position - player.position
	d.y = 0.0
	var ln := d.length()
	if ln < 0.72:
		var aside := (d / ln if ln > 0.05 else player.ahead().cross(Vector3.UP)) as Vector3
		_follower.step(aside * (0.72 - ln) * 7.0, delta)

## He never cuts a bend: at most this far from the middle of the road (the bridge has a rail).
func _keep_to_road() -> void:
	var mid := _road_point(_road_s(_follower.position))
	var off := _follower.position - mid
	off.y = 0.0
	var far := T.f("road.owner_max_off_m")
	if off.length() > far:
		var to := off.limit_length(far)
		_follower.position.x = mid.x + to.x
		_follower.position.z = mid.z + to.z

func _her_pace() -> float:
	return maxf(player.speed, engine.speed())

func _tick_follower(delta: float) -> void:
	if _follower != null:
		_follower.hush(delta)
	if _follower == null or _fol_state in ["off", "witness", "caught"]:
		return
	if _fol_state == "leader" and engine.has_flag("owner_behind"):
		_fol_begin_tail()                       # after the branch he walks behind you
		_fol_state = "behind"
	var dist := _flat(player.position - _follower.position)
	if player.position.distance_to(_fol_last_pp) < 0.002:
		_fol_still += delta
	else:
		_fol_still = 0.0
	_fol_last_pp = player.position
	var eyes := player.who.head()
	match _fol_state:
		"exit":
			var to: Vector3 = area.spots["follower_exit"][0]
			_fol_move_to(to, T.f("follower.exit_run_speed"), delta)
			if _flat(_follower.position - to) < 0.35:
				_fol_state = "wait_far"
		"wait_far":
			_follower.stop()
			_follower.face(player.position, delta, 5.0)
			_follower.who.look(eyes)
			if dist < T.f("follower.flee_m"):
				_fol_freeze()
			elif dist > T.f("follower.start_m") and not _in_lane():
				_fol_begin_tail()
		"tail":
			_fol_record()
			if _in_lane():
				_fol_state = "lane"
				if engine.mission != "follower":
					engine.set_mission("follower")
				return
			if dist < T.f("follower.flee_m"):
				_fol_freeze()
				return
			_fol_move_to(_fol_target(T.f("follower.lag_m")), _her_pace() * T.f("follower.speed_mult"), delta)
			_follower_hints()
		"lane":
			if not _in_lane():
				_fol_state = "wait_far"
				return
			_fol_move_to(_fol_mouth(), T.f("player.walk_speed") * 0.9, delta)
			if _flat(_follower.position - _fol_mouth()) < 0.45:
				_fol_state = "mouth"
				_fol_t = 0.0
		"frozen":
			# caught out in the open: he stands and stares; walk up to him and grab him
			_follower.stop()
			_follower.face(player.position, delta, 5.0)
			_follower.who.look(eyes)
			if dist > T.f("follower.start_m"):
				_fol_state = "wait_far"
		"mouth":
			# he stops at the corner, listens, then comes a few steps in: into your reach
			_fol_t += delta
			if _fol_t > 1.4 and dist > 1.7:
				_fol_move_to(_fol_mouth() + Vector3(0, 0, -2.4), T.f("player.walk_speed") * 0.55, delta, true)
			else:
				_follower.stop()
				_follower.face_dir(Vector3(0, 0, -1), delta, 6.0)
			_follower.who.look(eyes)
			if not _in_lane():
				_fol_state = "flee"
				_fol_t = 0.0
		"leader":
			# he walks ahead of you on his own side of the road, and hurries when you pass him
			var her_s := _road_s(player.position)
			var gap := _road_s(_follower.position) - her_s
			var way := (_road_point(her_s + T.f("road.lead_m") + 0.6) - _road_point(her_s + T.f("road.lead_m"))).normalized()
			var lead_to := _road_point(her_s + T.f("road.lead_m")) + way.cross(Vector3.UP) * T.f("road.owner_side_m")
			if dist > T.f("road.lead_wait_m") and gap > 0.0:
				lead_to = _follower.position            # too far ahead: wait for you
			var hurry := 1.0 + clampf((T.f("road.lead_m") - gap) * 0.22, 0.0, 0.8)
			_fol_move_to(lead_to, maxf(player.speed, 1.2) * T.f("road.owner_speed_mult") * hurry, delta, true)
			_give_way(delta)
			_keep_to_road()
		"behind":
			_fol_record()
			_fol_move_to(_fol_target(T.f("road.behind_lag_m")), _her_pace() * T.f("follower.companion_speed_mult"), delta, true)
			_give_way(delta)
			_follower.who.look(eyes)
		"companion":
			if area.id == "night_road" and player.position.x > -3.0:
				_fol_state = "leader"
			_fol_record()
			_fol_move_to(_fol_target(T.f("follower.companion_lag_m") * act2.lag()), _her_pace() * T.f("follower.companion_speed_mult"), delta, true)
			_give_way(delta)
		"flee":
			_fol_t += delta
			var away := (_follower.position - player.position).normalized()
			if away.length() < 0.1:
				away = Vector3.RIGHT
			_fol_move_to(_follower.position + away * 2.5, T.f("follower.exit_run_speed"), delta)
			if _fol_t > 1.8:
				_fol_state = "wait_far"

func _fol_freeze() -> void:
	_fol_state = "frozen"
	if not engine.has_flag("fol_frozen"):
		engine.set_flag("fol_frozen")
		hud.say(Text.INNER["fol_frozen"])
	if engine.mission != "follower":
		engine.set_mission("follower")

## The three thoughts while he follows: footsteps, "I stop, they stop", and the side lane.
func _follower_hints() -> void:
	if not engine.has_flag("fol_h1") and _fol_steps >= int(T.f("follower.first_hint_steps")):
		engine.set_flag("fol_h1")
		hud.say(Text.INNER["fol_steps"])
	elif engine.has_flag("fol_h1") and not engine.has_flag("fol_h2") and _fol_still >= T.f("follower.still_hint_s") and not hud.caption_busy():
		engine.set_flag("fol_h2")
		engine.set_mission("follower")
		hud.say(Text.INNER["fol_stop"])
	elif engine.has_flag("fol_h2") and not engine.has_flag("fol_h3") and _flat(player.position - _fol_mouth()) < T.f("follower.lane_hint_m") and not hud.caption_busy():
		engine.set_flag("fol_h3")
		hud.say(Text.INNER["fol_lane"])

## A free place for somebody who walks with her, a little behind.
func _beside(m: float) -> Vector3:
	for a in [PI, PI * 0.75, -PI * 0.75, PI * 0.5, -PI * 0.5, 0.0]:
		var q := player.position + player.ahead().rotated(Vector3.UP, a) * m
		if area.bounds.has_point(q + Vector3(0, 0.6, 0)) and area.is_free(q):
			return q
	return player.position

## After the grab scene he walks with you, just behind, to your house (mission "Go home").
func _walk_home_with_witness() -> void:
	_make_follower(_follower.position if _follower != null else _beside(T.f("follower.companion_lag_m")))
	_fol_begin_tail()
	_fol_state = "companion"

func _spawn_witness_at(spot: String) -> void:
	if _follower != null:
		_follower.queue_free()
		_follower = null
	var w := _someone(spot, "witness", "witness", {"stare": true, "knows": 2})
	w.clue = ""
	_fol_state = "witness"

# ---------------------------------------------------------------- the watch and the senses (scene 4)

## The coat's tick before you find the watch (louder close to the coat, upstairs), the watch's own tick
## once you carry it (only you seem to hear it), the far-off dog, in the harbor.
func _tick_senses(delta: float) -> void:
	var ticking_coat := _coat_ticking() and area.id == "house"
	var under := area.below(player.position)
	if ticking_coat and not under and engine.has_flag("tick_said1") and not engine.has_flag("tick_said2"):
		engine.set_flag("tick_said2")
		hud.say(Text.INNER["tick_louder"])
	var ticking_watch := engine.has_item("watch") and not engine.has_flag("watch_broken")
	if ticking_coat or ticking_watch:
		_watch_t -= delta
		if _watch_t <= 0.0:
			_watch_t = T.f("senses.tick_interval_s")
			if ticking_coat and under:
				TSfx.play(self, "tick", T.f("senses.tick_coat_db") - T.f("senses.tick_downstairs_db"))
			elif ticking_coat:
				var coat_at: Vector3 = area.interact("coat").get("pos", player.position)
				TSfx.play(self, "tick", T.f("senses.tick_coat_db") - clampf(_flat(player.position - coat_at) / T.f("senses.tick_falloff_m"), 0.0, 7.0))
			else:
				TSfx.play(self, "tick", T.f("senses.tick_db"))
	if engine.has_flag("senses") and area.id == "harbor":
		_bark_t -= delta
		if _bark_t <= 0.0:
			_bark_t = randf_range(T.f("senses.bark_min_s"), T.f("senses.bark_max_s"))
			TSfx.play(self, "bark", -12.0, randf_range(0.85, 1.1))

## The four beats along the harbor street: lamps too bright, a dog, the smells, the thirst.
func _sense_beat(id: String) -> void:
	engine.set_flag(id)
	var key: String = {"sense1": "sense_lamps", "sense2": "sense_dog", "sense3": "sense_smell", "sense4": "sense_thirst"}.get(id, "")
	if key != "":
		hud.say(Text.INNER[key])
	if id == "sense2":
		TSfx.play(self, "bark", -6.0)

# ---------------------------------------------------------------- the mirror

func _open_mirror() -> void:
	mode = "closeup"
	_cu = "in"
	_cu_t = 0.0
	halt()
	hud.prompt_at = Vector3.INF
	var q: Array = area.spots["mirror"]
	player.put(q[0], q[1])
	player.who.look(area.mirror.get("at", player.position + Vector3(0, 1.55, -1)))
	player.who.reach("hand_l", Vector3(0.072, 1.420, 0.098), 0.9, Vector3(-0.22, 0.06, -1.0), Vector3(-0.88, 0.36, -0.10))          # her hair drawn aside from the bite
	rig.at_mirror()
	engine.set_flag("mirror")
	TSfx.play(self, "pulse", -8.0)
	_throb_t = 0.0
	_add_journal("neck")
	hud.say(Text.INNER["mirror"], "inner", "", 3.0)

func _tick_closeup(delta: float) -> void:
	_cu_t += delta
	player.who.hobble = move_toward(player.who.hobble, 0.0, delta)
	match _cu:
		"in":
			hud.closeup = clampf(_cu_t / 0.6, 0.0, 1.0)
			if _cu_t >= 0.6:
				_cu = "hold"
				_cu_t = 0.0
		"hold":
			hud.closeup = 1.0
			hud.a_label = "ok"
			hud.a_active = true
		"out":
			hud.closeup = clampf(1.0 - _cu_t / 0.4, 0.0, 1.0)
			if _cu_t >= 0.4:
				hud.closeup = 0.0
				mode = "play"
				player.who.reach("hand_l", null, 0.5)
				rig.free_look()
				if engine.mission != "go_bar":
					engine.set_mission("find_out")
				hud.reveal("mission")
				hud.reveal("run")
				_apply_item_state()
				_think_after_mirror()

# ---------------------------------------------------------------- from one place to the next

func _go_area(id: String, spawn: String, autosave: bool) -> void:
	mode = "transition"
	_tr_phase = 0
	_tr_t = 0.0
	_tr_area = id
	_tr_spawn = spawn
	_tr_shift = Vector3.ZERO
	_tr_save = autosave
	_cand = {}
	hud.a_label = ""
	hud.prompt_at = Vector3.INF
	halt()
	_begin_load(id)

func _tick_transition(delta: float) -> void:
	_tr_t += delta
	var half := 0.5
	match _tr_phase:
		0:
			hud.fade = clampf(_tr_t / half, 0.0, 1.0)
			if _tr_t >= half:
				hud.fade = 1.0
				_tr_phase = 1
				_tr_t = 0.0
		1:
			_begin_load(_tr_area)                               # (nothing to do if it is under way)
			if not _load_ready(_tr_area):
				if _tr_t > 0.7:
					hud.loading = minf(1.0, hud.loading + delta * 2.0)
				return
			_load_area(_tr_area)
			var q: Array = area.spawns.get(_tr_spawn, [player.position + _tr_shift, player.yaw])      # ("" = where she stands: in the covered way)
			player.put(Vector3(q[0].x, area.ground(q[0]) + (0.0 if area.low < 0.0 else q[0].y), q[0].z), q[1])
			engine.pos = Vector2(player.position.x, player.position.z)
			engine.below = area.below(player.position)
			engine.yaw = player.yaw
			if _tr_area == "street":
				engine.burned_this_visit = false
			if _tr_hour >= 0.0:
				clock.skip_to(_tr_hour)
				_tr_hour = -1.0
			rig.snap(player.yaw)
			_apply_item_state()
			_sun_mix = 0.0
			_update_sky(true)
			_tr_phase = 2
			_tr_t = 0.0
			hud.loading = 0.0
			if area.id == "cigar_shop" and engine.has_flag("blackout") and not engine.has_flag("storeroom_scene"):
				_lie_down("cot")
			act2.arrive()
			hud.place(act2.title())
		2:
			if _tr_hold > 0.0:
				_tr_hold -= delta                 # a blackout: stay in the dark a while
				_tr_t = 0.0
				hud.fade = 1.0
				return
			hud.fade = clampf(1.0 - _tr_t / half, 0.0, 1.0)
			if _tr_t >= half:
				hud.fade = 0.0
				mode = "play"
				if _tr_save:
					save_game()
				_on_area_ready()

# ---------------------------------------------------------------- where the story stops (turned2_act2.gd ending(): the greenhouse)

var _ending := -1.0

## The camera leaves her at the door: up and back from the house in the vines, its one lit window, the wood.
func _begin_ending() -> void:
	mode = "ending"
	_ending = 0.0
	halt()
	hud.prompt_at = Vector3.INF
	hud.a_label = ""
	if not act2.ending():
		rig.away_from(area.interact("priest_door").get("mark", player.position))
	_after(2.4, hud.banner.bind(Text.BANNER_TBC, T.f("ui.ending_s") - 3.4))
	TSfx.play(self, "owl", -10.0)

func _tick_ending(delta: float) -> void:
	_ending += delta
	hud.closeup = smoothstep(0.0, 1.0, _ending)      # the film bars
	if _ending > T.f("ui.ending_s"):
		_ending_over()

func _ending_over() -> void:
	_ending = -1.0
	hud.closeup = 0.0
	mode = "play"
	act2.after_ending()
	rig.free_look()
	save_game()

## Far off over the sea, on a wet night: a flash, and the thunder some seconds after it.
var _storm_t := 14.0
func _tick_storm(delta: float) -> void:
	if area == null or area.id != "harbor" or look.night < 0.5:
		return
	_storm_t -= delta
	if _storm_t <= 0.0:
		_storm_t = randf_range(T.f("storm.min_s"), T.f("storm.max_s"))
		look.lightning()
		_after(0.16, look.lightning)
		_after(randf_range(1.4, 3.2), TSfx.play.bind(self, "thunder", -9.0, randf_range(0.85, 1.05)))

## Resumed in the storeroom scene: already sitting up once the scene has passed "cot:wake".
func _cot_resume() -> void:
	var nodes: Dictionary = dlg.scenes.get("storeroom_wake", {}).get("nodes", {})
	var id := str(dlg.scenes.get("storeroom_wake", {}).get("start", ""))
	var seen := 0
	while id != "" and nodes.has(id) and seen < 50:
		if "cot:wake" in nodes[id].get("effects", []):
			_sit_up()
			return
		if id == dlg.node_id:
			return
		id = str(nodes[id].get("next", ""))
		seen += 1

## What happens on arriving somewhere (after the fade in, and on Resume): the bar's scene.
func _on_area_ready() -> void:
	if act2.ready():
		pass
	elif area.id == "bar" and not engine.has_flag("bar_scene"):
		start_dialogue("bar_shout")
	elif area.id == "house" and engine.has_flag("witness_home") and not engine.has_flag("matches_shown"):
		_spawn_witness_at("witness")    # in the hall, by the stairs
		if _coat_ticking() and not engine.has_flag("tick_said1"):
			engine.set_flag("tick_said1")
			hud.say(Text.INNER["tick_faint"])
	elif area.id == "house" and act2.to_shop_with_him():
		_spawn_witness_at("witness")
	elif area.id == "cigar_shop":
		if not engine.has_flag("shop_scene"):
			_spawn_witness_at("witness_shop")
			start_dialogue("shop_visit")
		elif engine.has_flag("blackout") and not engine.has_flag("storeroom_scene"):
			# she lies on the cot through the scene (owner's SL-03 / SL-04, DECISIONS B-26); "cot:wake" sits her up
			_lie_down("cot")
			if dlg.active and dlg.scene_id == "storeroom_wake":
				_cot_resume()                     # Resume in the middle of the scene
			else:
				start_dialogue("storeroom_wake")
	elif area.id == "bakery" and not engine.has_flag("bakery_seen"):
		engine.set_flag("bakery_seen")
		hud.say(Text.INNER["bakery_in"])
	elif area.id == "night_road":
		engine.set_flag("senses")
		if engine.has_flag("left_old_man"):                     # on her way back: alone
			pass
		elif engine.has_flag("walk1") or player.position.x > -3.0:
			_make_owner(_road_point(_road_s(player.position) + T.f("road.lead_m")))
		else:                                                  # still in the covered way from the harbor: he comes out of it with her (and leads from there, _tick_follower)
			_make_owner(_beside(T.f("follower.companion_lag_m")))
			_fol_begin_tail()
		if engine.has_flag("left_old_man"):
			pass
		elif not engine.has_flag("walk1") and player.position.x <= -3.0:
			_fol_state = "companion"
		elif engine.has_flag("owner_behind"):
			_follower.position = _beside(T.f("road.behind_lag_m") * 0.5)
			_fol_begin_tail()
			_fol_state = "behind"
		else:
			_fol_state = "leader"
	elif area.id == "harbor":
		engine.set_flag("senses")
		if engine.has_flag("watch_shown") and not engine.has_flag("met_old_man"):      # out of his shop, along the quay and through the gate
			_make_owner(_beside(T.f("follower.companion_lag_m")))
			_fol_begin_tail()
			_fol_state = "companion"
		if engine.has_flag("matches_shown") and not engine.has_flag("witness_gone"):
			_make_follower(_beside(T.f("follower.companion_lag_m")))
			_fol_begin_tail()
			_fol_state = "companion"
	elif area.id == "street":
		if act2.to_shop_with_him():
			_make_follower(_beside(T.f("follower.companion_lag_m")))      # they walk to the cigar shop together
			_fol_begin_tail()
			_fol_state = "companion"
		elif engine.has_flag("witness_met") and engine.has_flag("witness_home"):
			pass                                  # he is in the house
		elif engine.has_flag("witness_met"):
			_walk_home_with_witness()
		elif engine.has_flag("followed"):
			_make_follower(_beside(T.f("follower.lag_m") + 1.2))
			_fol_begin_tail()
		elif engine.has_flag("bar_thrown"):
			if not engine.has_flag("hot_said") and clock.intensity() > 0.0:
				engine.set_flag("hot_said")
				hud.say(Text.INNER["sun_hot"])        # out of the pub into the daylight (owner 2026-11-03)
			_after(T.f("follower.door_delay_s"), _follower_begin)
	if not area.indoor and not engine.has_flag("hint_run"):
		_after(6.0, _hint_run)
	_plan_ahead()

## Out of doors for the first time: how she runs.
func _hint_run() -> void:
	if mode != "play" or area.indoor or engine.has_flag("hint_run"):
		return
	if hud.caption_busy():
		_after(1.5, _hint_run)
		return
	engine.set_flag("hint_run")
	hud.say(Text.INNER[{"keys": "hint_run_keys", "gamepad": "hint_run_pad"}.get(hud.hands(), "hint_run")])

## The place she will most likely walk into next gets built while she looks round (only with cores to spare).
func _plan_ahead() -> void:
	if sync_load or OS.get_processor_count() < 6 or mode == "transition":
		return
	var next: String = {"house": "street", "street": "bar" if engine.mission == "go_bar" else "house", "harbor": "cigar_shop"}.get(area.id, "")
	if act2.next_place() != "":
		next = act2.next_place()
	if next != "" and not _keep.has(next) and not (next in OUTDOOR and not _plans.is_empty()):
		_begin_load(next)

# ---------------------------------------------------------------- the alley: B unlocks

func _enter_alley() -> void:
	engine.set_flag("alley")
	if engine.unlock_button("b"):
		hud.reveal("b")
		hud.banner(Text.BANNER_NEW)
		TSfx.play(self, "unlock", -4.0)
		_add_journal("alley")
		_after(3.4, _say_alley_hint)
	save_game()

func _say_alley_hint() -> void:
	if mode == "play":
		hud.say(Text.INNER["alley_hint"])

# ---------------------------------------------------------------- death by sun

func _start_dying() -> void:
	mode = "dying"
	_die_t = 0.0
	_die_done = false
	halt()
	player.who.play("Death01", 0.15)
	_burn_amt = 0.0
	TSfx.play(self, "death", -2.0)
	hud.release_inputs()

func _tick_dying(delta: float) -> void:
	_die_t += delta
	var total := T.f("death.fade_s")
	var half := total * 0.5
	if _die_t < half:
		hud.fade = clampf(_die_t / half, 0.0, 1.0)
		return
	if not _die_done:
		_die_done = true
		_respawn()
		if mode != "dying":
			return
	hud.fade = clampf(1.0 - (_die_t - half) / half, 0.0, 1.0)
	if _die_t >= total:
		hud.fade = 0.0
		mode = "play"

## Back in the same place, moved to the nearest shade within 3 m (else the nearest shade anywhere nearby).
func _respawn() -> void:
	if act2.city.shelters.carried():                          # (on the road of the three: where she slept last)
		engine.apply_death()
		player.who.play("Idle_Loop", 0.0)
		stat_event.emit("died")
		var to: Array = act2.city.shelters.home()
		_go_area(to[0], to[1], true)
		_tr_t = 0.5                                             # (it is black already)
		return
	var spot := area.nearest_shade(player.position, T.f("death.shade_radius_m"), sun_dir())
	if spot == Vector3.INF:
		spot = area.nearest_shade(player.position, T.f("death.fallback_shade_radius_m"), sun_dir())
	if spot != Vector3.INF:
		spot.y = area.ground(spot)
		player.put(spot, player.yaw)
	engine.apply_death()
	engine.pos = Vector2(player.position.x, player.position.z)
	player.who.play("Idle_Loop", 0.0)
	_shaded = true
	_shade_t = 0.3
	_sun_mix = 0.0
	rig.snap(player.yaw)
	stat_event.emit("died")
	hud.say(Text.INNER["died_first"] if engine.deaths <= 1 else Text.INNER["died_again"])

# ---------------------------------------------------------------- save

func save_game() -> void:
	if discard or mode in ["transition", "squeeze"] or mode == "dying" or not engine.has_flag("control"):
		return
	engine.pos = Vector2(player.position.x, player.position.z)
	engine.yaw = player.yaw
	Save.write(engine, clock, dlg)

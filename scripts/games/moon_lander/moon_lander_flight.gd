extends Control

## Moon Lander RELOADED, the playing part: the 3D world in its own viewport, the readouts, the modes, the result
## card, credits, Continue, saving. moon_lander_game.gd owns the kit (Home, pause, Options) and Classic; this node
## sits under them and is hidden while Classic is played. The menus (moon_lander_carousel.gd) talk to this node.

const Rules = preload("res://scripts/games/moon_lander/moon_lander_reloaded.gd")
const World = preload("res://scripts/games/moon_lander/moon_lander_world.gd")
const Hud = preload("res://scripts/games/moon_lander/moon_lander_hud.gd")
const Card = preload("res://scripts/games/moon_lander/moon_lander_result.gd")
const Prog = preload("res://scripts/games/moon_lander/moon_lander_progress.gd")
const Ships = preload("res://scripts/games/moon_lander/moon_lander_ships.gd")
const HomeKit = preload("res://scripts/games/moon_lander/home_kit.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/moon_lander/sound_lib.gd")

const MISSION_NAMES := {"land": "Touchdown", "collect": "Crystals", "rescue": "Rescue", "race": "Gates", "cargo": "Cargo", "precision": "Precision", "fuel": "Low Fuel"}
const ABILITY_NAMES := {"hover": "Hover", "boost": "Boost", "shield": "Shield"}
const ABILITY_WORDS := {"hover": "Stops you in mid-air", "boost": "A huge push the way you point", "shield": "Nothing can hurt you for a moment"}
const PAD_OF := {"boost": "b", "shield": "x", "hover": "y"}
const TINTS := {"boost": Color("ff8a3a"), "shield": Color("4ab8ff"), "hover": Color("58e08a")}
const CARD_AFTER := 1.7
const CREDITS_STAR := 30
const CREDITS_AGAIN := 10
const CREDITS_PERSON := 8
const CREDITS_DAILY := 60
const CREDITS_MEDAL := [0, 15, 25, 40]
const DIM_FROM := 1.0 / 36.0         # slower than this for a while: draw the 3D part a little coarser

var game                              # moon_lander_game.gd
var home: Control:                    # the kit
	get:
		return game.home
var info:
	get:
		return game.info
var e                                 # the rules of this flight
var prog := Prog.new()
var world = World.new()
var hud := Hud.new()
var card := Card.new()                # the game adds it above the pad
var box := SubViewportContainer.new()
var port := SubViewport.new()
var pause_btn := Button.new()

var started := false
var mode := "campaign"
var level := 1
var seed_add := 0
var helped := false
var paid := 0                         # people / landings already paid out in this run
var run_credits := 0
var over_t := 0.0                     # counts down to the result card
var next_t := 0.0                     # expedition: to the next map / the next lander
var steady := true
var graphics := 0                     # 0 auto, 1 light, 2 full
var thrust_now := false
var paint: int:
	get:
		return game.paint
var _card := {}
var _loops := {}
var _slow_t := 0.0
var _shown := ""                      # which lander + paint hangs in the hangar
var _low_said := false
var _pads_seen := {}
var dev := false                      # the testing panel was used: nothing counts until the menus
var dev_box: Control
var _dev_frozen := false
var _dev_slow := false
var _dev_god := false
var _dev_marks := {}                  # the switches' buttons
var _dev_taps: Array = []

func _init() -> void:
	name = "Reloaded"
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	port.own_world_3d = true
	port.handle_input_locally = false
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(port)
	world.quality = _quality()
	port.add_child(world)
	World.set_port(port, world.quality)
	world.boom_heard = _on_boom
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.world = world
	hud.visible = false
	pause_btn.text = "⏸"
	pause_btn.name = "Pause"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)
	pause_btn.position = Vector2(16, 20)
	pause_btn.visible = false
	pause_btn.pressed.connect(game._on_pause)
	add_child(pause_btn)
	card.picked.connect(_on_card)
	resized.connect(_fit)
	prog.link(self, _on_cloud)
	_menu_map()
	_fit()

func _quality() -> int:
	var best := World.best_quality()
	if graphics == 0:
		return best
	return mini(best, 1) if graphics == 1 else (2 if best > 0 else 0)

func _fit() -> void:
	if size.x < 8.0:
		return
	world.resize(size)
	_dev_fit()
	hud.top = 96.0
	hud.bottom = 300.0
	var tall := size.y > size.x * 0.9
	if world.menu == "hangar":
		world.menu_at = Vector2(0.0, 0.30) if tall else Vector2(0.44, 0.0)
	else:
		world.menu_at = Vector2(0.0, 0.16) if tall else Vector2(0.42, 0.0)

func _on_cloud() -> void:
	if home and home._style:
		home._style.refresh()

# ---------- behind the menus ----------

func _colors(i: int) -> Array:
	return Ships.PAINTS[i if may_paint(i) or world.menu == "hangar" else 0]

## The next mission's own world waits behind the Landing.
func _menu_map() -> void:
	var m := Rules.new()
	m.prepare("campaign", prog.next_mission(), prog.ship())
	world.menu = "home"
	world.skull = game.voodoo_on
	world.skull_tex = game._skull_tex()
	var c := _colors(paint)
	_shown = "%s %d" % [prog.ship(), paint]
	world.setup(m, c[2], c[3])

func menu_shows(id: String) -> void:
	if id == "landing" and game.classic.visible:      # straight from a Classic game (the review tools; Home itself loads the scene again)
		game.classic.visible = false
		game.started = false
		game.touch_pad.visible = false
		visible = true
	var live := id in ["", "landing", "hangar"]
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	world.awake = live
	world.menu = "hangar" if id == "hangar" else "home"
	if id != "hangar":
		show_lander(prog.ship(), paint)
	_fit()

func show_lander(ship: String, p: int) -> void:
	var key := "%s %d" % [ship, p]
	if key == _shown:
		return
	_shown = key
	var c := _colors(p)
	world.set_lander(ship, c[2], c[3])

func set_skull(on: bool) -> void:
	if not is_node_ready() or world.skull == on:
		return
	if started or world.e == null:
		return
	world.skull = on
	_menu_map()

func may_paint(i: int) -> bool:
	return HomeKit.full_access() or (int(Ships.PAINTS[i][4]) >= 0 and prog.owns_paint(i))

## The hangar's one button: fly it, buy it, or see what subscribers get.
func hangar_act(tab: String, item: int) -> void:
	match tab:
		"ships":
			var id: String = Ships.ORDER[item]
			if not prog.owns_ship(id):
				if not prog.pay(Prog.gear_price(int(Ships.SHIPS[id].price), HomeKit.full_access())):
					return
				prog.d.ships.append(id)
				_sound("reward/powerup")
			prog.d.ship = id
		"up":
			var id: String = Ships.UP_ORDER[item]
			var r := prog.rank(id)
			if r >= Ships.rank_max(id) or not prog.pay(Prog.gear_price(Ships.rank_price(id, r), HomeKit.full_access())):
				return
			prog.d.up[id] = r + 1
			_sound("reward/powerup")
		"paint":
			if not may_paint(item):
				if int(Ships.PAINTS[item][4]) < 0:
					home.open_offer({}, _paint_unlocked.bind(item))
					return
				if not prog.pay(int(Ships.PAINTS[item][4])):
					return
				prog.d.paints.append(item)
				_sound("reward/powerup")
			game.set_paint(item)
	prog.save()

func _paint_unlocked(item: int) -> void:
	game.set_paint(item)
	if home._style:
		home._style._show_item()

func mode_line(m: String) -> String:
	match m:
		"campaign": return "★ %d / %d" % [prog.all_stars(), Rules.LEVELS * 3]
		"expedition": return tr("Best: %s") % str(_stat("RELOADED best score"))
		"rescue": return tr("Best: %s") % str(int(prog.d.best_rescue))
		"race":
			var n := 0
			for w in 8:
				n += int(Prog.medal(w, prog.race_best(w)) == 3)
			return tr("Gold medals: %d / %d") % [n, 8]
		"daily": return tr("Done for today") if prog.daily_done() else tr("+%d credits") % CREDITS_DAILY
		"classic": return tr("Best: %s") % str(_stat("Best score"))
	return ""

func _stat(k: String) -> int:
	return int(info.get_stat(k)) if info else 0

static func clock_text(t: float) -> String:
	return "%d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)]

# ---------- starting ----------

func play_campaign(lv: int) -> void:
	start("campaign", lv)

func play_classic() -> void:
	game._new_game()

func play_mode(m: String, w: int = -1) -> void:
	match m:
		"race": start(m, clampi(w, 0, 7) * 8 + 3)
		"rescue": start(m, (randi() % prog.open_worlds()) * 8 + 4)
		"daily":
			var d := Prog.day_number()
			start(m, (d * 11) % Rules.LEVELS + 1, d)
		_: start("expedition", 1)

func restart() -> void:
	start(mode, level if mode != "expedition" else 1, seed_add)

func start(m: String, lv: int, sd: int = 0) -> void:
	SaveUtil.delete(game.SAVE_PATH)
	mode = m
	level = lv
	seed_add = sd
	helped = false
	paid = 0
	run_credits = 0
	e = Rules.new()
	e.open_abilities = Rules.UNLOCKS.keys() if dev else prog.abilities()
	e.assist = steady
	e.prepare(m, lv, prog.ship(), prog.ranks(), sd)
	_begin()

func _begin() -> void:
	game.enter_reloaded()
	started = true
	_dev_frozen = false
	e.god = _dev_god
	hud.dev = dev
	_dev_words()
	over_t = 0.0
	next_t = 0.0
	_card = {}
	card.visible = false
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hud.e = e
	hud.big_t = 0.0
	hud.visible = true
	pause_btn.visible = true
	_map_ready()

func _map_ready() -> void:
	_low_said = false
	world.menu = ""
	_shown = ""
	var c := _colors(paint)
	world.setup(e, c[2], c[3])
	_pad_parts()
	var sub: String = hud.task_text()
	var top := tr("Mission %d") % e.level
	match mode:
		"expedition": top = tr("Level %d") % e.level
		"rescue":
			top = tr("Rescue")
			sub = tr("Save as many as you can")
		"race":
			top = tr("Gate Race")
			sub = tr("Fly through every gate")
		"daily": top = tr("Daily Flight")
	hud.say(top, sub, Color.WHITE, 2.8)
	for k in e.open_abilities:       # the first flight with a new ability says what it does
		if mode == "campaign" and int(Rules.UNLOCKS[k]) == e.level - 1 and prog.stars(e.level) == 0:
			hud.say(tr("New: %s") % tr(ABILITY_NAMES[k]), tr(ABILITY_WORDS[k]), TINTS[k], 4.5)

func leave() -> void:
	started = false
	hud.visible = false
	pause_btn.visible = false
	card.visible = false
	if dev_box:
		dev_box.visible = false
	_quiet()

# ---------- flying ----------

func _process(dt: float) -> void:
	if not visible or not started:
		return
	_adapt(dt)
	dt = minf(dt, 0.05)
	if _dev_frozen:                  # the testing panel holds the world still
		_quiet_loops()
		return
	if _dev_slow:
		dt *= 0.35
	var v: Vector2 = game.stick()
	thrust_now = game.thrust
	var res: String = ""
	if over_t <= 0.0 and next_t <= 0.0:
		res = e.fly(dt, v.x, thrust_now)
	for ev in e.events:
		_event(ev)
	e.events.clear()
	if res == "landed":
		_landed()
	elif res == "crashed":
		_crashed()
	world.tick(dt, thrust_now and (e.fuel > 0.0 or mode == "race"))
	hud.head = _head()
	hud.tick(dt)
	_sounds(dt)
	_pad_states()
	if not _low_said and e.state == "flying" and mode != "race" and e.fuel < e.max_fuel() * 0.2:
		_low_said = true
		_sound("scifi/computer_noise", -8.0)
	if next_t > 0.0:
		next_t -= dt
		if next_t <= 0.0:
			_go_on()
	elif over_t > 0.0:
		over_t -= dt
		if over_t <= 0.0:
			_show_card()

func _head() -> String:
	match mode:
		"rescue": return clock_text(e.time_left)
		"expedition": return str(e.score) + "   " + "▲".repeat(maxi(0, e.landers))
	return clock_text(e.flight_time)

## A device that cannot keep up gets a coarser 3D picture, step by step; words and buttons stay sharp.
func _adapt(dt: float) -> void:
	if graphics == 2:
		return
	_slow_t = maxf(0.0, _slow_t + (dt if dt > DIM_FROM else -dt * 0.7))
	if _slow_t > 1.6 and port.scaling_3d_scale > 0.5:
		port.scaling_3d_scale = maxf(0.5, port.scaling_3d_scale - 0.1)
		_slow_t = 0.0

func use(which: String) -> void:
	if started and e.state == "flying" and e.use(which):
		_pad_states()

func _event(ev: Array) -> void:
	world.on_event(ev)
	match str(ev[0]):
		"use":
			_sound({"boost": "scifi/space_engine_small", "shield": "scifi/force_field", "hover": "scifi/force_field"}[ev[1]], -3.0)
		"bump":
			_sound("impact/metal_heavy" if float(ev[1]) > 40.0 else "impact/metal_medium", -4.0)
			_buzz(40)
		"splash": _sound("impact/soft_heavy" if ev[1] == "lava" else "scifi/slime", -3.0, 0.7)
		"burn":
			_sound("scifi/thruster_fire" if not ev[3] else "scifi/force_field", -8.0, 0.8)
			if not ev[3]:
				_buzz(35)
				hud.say(tr("Lava! Get out!") if ev[1] == "lava" else tr("Acid! Get out!"), "", Hud.BAD, 0.7)
		"hurt":
			if not str(ev[2]) in Rules.STEADY:
				_sound("impact/plate_heavy", -4.0)
				_buzz(60)
			hud.hit = maxf(hud.hit, clampf(float(ev[1]) / 30.0, 0.25, 1.0))
		"blocked": _sound("scifi/force_field", -6.0)
		"dock":
			_sound("impact/soft_heavy", -2.0)
			if not ev[1]:
				hud.say(tr("Hard landing!"), "", Hud.BAD, 1.2)
		"board":
			_sound("reward/coin_plingy", -4.0)
			hud.say(tr("Aboard!"), "", Hud.OK, 1.0)
		"full": hud.say(tr("Full: fly to the base"), "", Hud.GOLD, 1.6)
		"load": _sound("impact/metal_light", -2.0)
		"deliver":
			_sound("reward/accomplished", -5.0)
			hud.say(tr("Delivered!"), "", Hud.OK, 1.2)
			if mode == "rescue" and info and not dev:
				info.add("People rescued", int(ev[1]))
		"wave": hud.say(tr("More people are calling!"), "", Hud.GOLD, 1.8)
		"item":
			_sound("reward/coin_plingy" if ev[1] == "crystal" else "reward/powerup", -5.0)
			var w: String = {"fuel": "Fuel", "repair": "Repaired", "battery": "Charged"}.get(ev[1], "")
			if w != "":
				hud.say(tr(w), "", Hud.OK, 0.9)
		"gate": _sound("reward/coin_short", -4.0, 1.0 + 0.04 * e.gate_i)
		"time": hud.say(tr("Time is up!"), "", Hud.GOLD, 1.6)

func _landed() -> void:
	world.on_event(["land", e.soft])
	_sound("impact/soft_heavy", -3.0)
	if mode != "race":
		if info and not dev:
			info.add("RELOADED landings")
	if mode == "expedition":
		var c := 5 * int(e.last_pad.get("mult", 1)) if not dev else 0
		prog.earn(c)
		run_credits += c
		prog.save()
		_sound("reward/accomplished", -5.0)
		hud.say(tr("Landed! +%d") % e.last_points, tr("+%d credits") % c, Hud.OK, 1.8)
		next_t = CARD_AFTER
		return
	hud.say(tr("Finish!") if mode == "race" else tr("Landed!"), "", Hud.OK, 1.6)
	over_t = CARD_AFTER
	_finish(true)

func _crashed() -> void:
	if e.state == "over":                 # rescue: the time is up, the lander is whole
		over_t = CARD_AFTER
		_finish(false)
		return
	world.on_event(["crash"])
	_sound("scifi/explosion_crunch", -2.0)
	_buzz(160)
	if mode == "race":
		hud.say(tr("Crashed!"), tr("+3 seconds"), Hud.BAD, 1.3)
		next_t = 1.3
	elif mode == "expedition" and e.landers > 0:
		hud.say(tr("Crashed!"), tr("Landers left: %d") % e.landers, Hud.BAD, 1.7)
		next_t = CARD_AFTER
	else:
		hud.say(tr("Crashed!"), "", Hud.BAD, 1.6)
		over_t = CARD_AFTER
		_finish(false)

func _go_on() -> void:
	var lv: int = e.level
	e.next()
	if e.level != lv:
		_map_ready()
		if e.world_level() == 1:
			hud.say(tr(e.world().name), tr("World %d") % (e.world_index() + 1), Hud.GOLD, 2.6)

# ---------- the end of a flight ----------

## Books everything at once (leaving during the last seconds loses nothing); the card follows.
func _finish(good: bool) -> void:
	SaveUtil.delete(game.SAVE_PATH)
	if dev:
		_dev_card(good)
		return
	var c := {"title": "", "more": [], "main": ["again", tr("TRY AGAIN")]}
	var home_word := ["home", tr("Home")]
	var gained := 0
	var note := PackedStringArray()
	match mode:
		"campaign":
			if good:
				var st: int = e.stars()
				var had := prog.stars(level)
				var before := prog.abilities()
				gained = maxi(0, st - had) * CREDITS_STAR if st > had else CREDITS_AGAIN
				prog.d.stars[str(level)] = maxi(st, had)
				c.title = tr("Mission done")
				c.stars = st
				note.append(clock_text(e.flight_time))
				if st < 3:
					note.append(tr("3 stars: no damage, under %s") % clock_text(e.par()))
				for k in prog.abilities():
					if not before.has(k):
						note.append(tr("New: %s") % tr(ABILITY_NAMES[k]))
				if level < Rules.LEVELS:
					c.main = ["next", tr("NEXT")]
					c.more = [["again", tr("Again")], ["map", tr("Map")], home_word]
				else:
					c.main = ["map", tr("Map").to_upper()]
					c.more = [["again", tr("Again")], home_word]
				if info:
					info.high("Campaign stars", prog.all_stars())
			else:
				c.title = tr("Crashed!")
				note.append(tr("Mission %d") % level + "   ·   " + tr(MISSION_NAMES[e.mission]))
				c.more = [["continue", ""], ["map", tr("Map")], home_word]
		"expedition":
			c.title = tr("Out of landers!")
			c.main = ["again", tr("PLAY AGAIN")]
			c.more = [["continue", ""], home_word]
			note.append(tr("Score: %d") % e.score + "   ·   " + tr("Level %d") % e.level)
			_record("RELOADED best score", e.score, note)
			if info and not helped:
				info.add("RELOADED games")
				info.high("RELOADED highest level", e.level)
			gained = 0                      # paid at every landing
		"rescue":
			c.title = tr("Time is up!") if e.time_left <= 0.0 else tr("Crashed!")
			c.main = ["again", tr("PLAY AGAIN")]
			c.more = [["continue", ""], home_word]
			note.append(tr("People saved: %d") % e.saved)
			gained = (e.saved - paid) * CREDITS_PERSON
			prog.d.people = int(prog.d.people) + e.saved - paid
			paid = e.saved
			if not helped and e.saved > int(prog.d.best_rescue):
				prog.d.best_rescue = e.saved
				note.append(tr("New best!"))
			if info and not helped:
				info.high("Best rescue", e.saved)
		"race":
			var w: int = e.world_index()
			var t: float = e.flight_time
			var had := prog.race_best(w)
			var m := Prog.medal(w, t)
			c.title = tr("Finish!")
			c.medal = m
			gained = CREDITS_MEDAL[m] if m > Prog.medal(w, had) else 5
			note.append(clock_text(t))
			if had <= 0.0 or t < had:
				prog.d.race[str(w)] = t
				if had > 0.0:
					note.append(tr("New best!"))
			if m < 3:
				note.append(tr(["Bronze medal", "Silver medal", "Gold medal"][m]) + " " + clock_text(float(Rules.RACE_PAR[w]) * [1.5, 1.2, 1.0][m]))
			c.main = ["again", tr("AGAIN")]
			c.more = [["tracks", tr("Tracks")], home_word]
			if info and m == 3 and Prog.medal(w, had) < 3:
				info.add("Race gold medals")
		"daily":
			if good:
				c.title = tr("Daily done")
				c.stars = 1 + int(e.damage_taken <= 0.0) + int(e.hull >= e.max_hull() * 0.5)
				note.append(clock_text(e.flight_time))
				if not prog.daily_done():
					prog.d.daily = Prog.today()
					prog.d.days = int(prog.d.days) + 1
					gained = CREDITS_DAILY
					if info:
						info.add("Daily flights")
				note.append(tr("A new one tomorrow"))
				c.main = ["home", tr("HOME")]
				c.more = [["again", tr("Again")]]
			else:
				c.title = tr("Crashed!")
				c.more = [["continue", ""], home_word]
	if gained > 0:
		prog.earn(gained)
		run_credits += gained
	if run_credits > 0:
		note.append(tr("+%d credits") % run_credits)
	if helped and mode in ["expedition", "rescue"]:
		note.append(tr("Record counted before the Continue."))
	prog.save()
	c.lines = "\n".join(note)
	c.good = good or mode == "race"
	_card = c

func _record(key: String, v: int, note: PackedStringArray) -> void:
	if info and not helped and v > 0 and info.high(key, v):
		note.append(tr("New best!"))
		info.celebrate(tr("New best!"))

func _may_continue() -> bool:
	return not helped and not _card.is_empty() and _card.more.any(func(m): return m[0] == "continue")

func _show_card() -> void:
	started = false
	_quiet()
	hud.visible = false
	pause_btn.visible = false
	var c := _card.duplicate(true)
	var left: int = HomeKit.helps_left(home._game_id())
	c.more = c.more.filter(func(m): return m[0] != "continue" or not helped)
	for m in c.more:
		if m[0] == "continue":
			m[1] = "❤ " + tr("Continue")
			if left <= 0:
				m.append(true)
	# a long run is worth the help: there Continue is the big button; a mission is simply flown again
	if left > 0 and not helped and not dev and mode in ["expedition", "rescue"]:
		c.more = [c.main] + c.more.filter(func(m): return m[0] != "continue")
		c.more[0] = ["again", tr("Again")]
		c.main = ["continue", tr("Continue").to_upper() + "  ❤ %d" % left]
	card.open(c)
	_sound("jingles/win_succeeded" if c.good else "jingles/lose_failed", -6.0)

func _on_card(what: String) -> void:
	match what:
		"next": start("campaign", mini(level + 1, Rules.LEVELS))
		"again": restart()
		"home": home.go_home()
		"map", "tracks": game.home_at("campaign" if what == "map" else "race")
		"continue":
			if HomeKit.helps_left(home._game_id()) <= 0:
				card.say_out(HomeKit.help_out_text(home._game_id()))
			else:
				home.try_help(help_continue)

## The one help: whole again above the last safe place, everything done so far kept. Once a flight.
func help_continue() -> bool:
	if not _may_continue() or started:
		return false
	e.revive()
	helped = true
	started = true
	over_t = 0.0
	run_credits = 0
	card.visible = false
	hud.visible = true
	pause_btn.visible = true
	hud.say(tr("Go on!"), "", Hud.OK, 1.4)
	_sound("reward/powerup")
	save_run()
	return true

# ---------- saving ----------

func save_run() -> void:
	if not started or over_t > 0.0:
		return                        # the flight is booked already
	if next_t > 0.0:                 # between two maps: go on first, then save
		next_t = 0.0
		_go_on()
	if e.state != "flying":
		return
	SaveUtil.write(game.SAVE_PATH, {"reloaded": true, "mode": mode, "score": e.score, "level": e.level, "landers": e.landers,
		"helped": helped, "seed": seed_add, "paid": paid, "credits": run_credits, "dev": dev, "flight": e.snapshot()})

func resume_text(d: Dictionary) -> String:
	var lv := int(d.get("level", 1))
	match str(d.get("mode", "expedition")):
		"campaign": return tr("Mission %d") % lv
		"rescue": return tr("Rescue")
		"race": return tr("Gate Race")
		"daily": return tr("Daily Flight")
	return tr("Level %d") % lv

func load_run(d: Dictionary) -> void:
	mode = str(d.get("mode", "expedition"))
	level = int(d.get("level", 1))
	seed_add = int(d.get("seed", 0))
	helped = bool(d.get("helped", false))
	dev = bool(d.get("dev", false))
	paid = int(d.get("paid", 0))
	run_credits = int(d.get("credits", 0))
	e = Rules.new()
	e.open_abilities = Rules.UNLOCKS.keys() if dev else prog.abilities()
	e.prepare(mode, level, prog.ship(), prog.ranks(), seed_add)
	if d.has("flight"):
		e.restore(str(d.flight))
	else:                            # saved by the game before 2026-12-29: score, level and landers
		e.score = int(d.get("score", 0))
		e.landers = maxi(1, int(d.get("landers", 3)))
	e.assist = steady
	_begin()

# ---------- the pad ----------

func _pad_parts() -> void:
	var p: Control = game.touch_pad
	if p == null:
		return
	for k in PAD_OF:
		var on: bool = e.open_abilities.has(k)
		p.set_hidden(PAD_OF[k], not on)
		if on:
			p.set_state(PAD_OF[k], {"sub": tr(ABILITY_NAMES[k]), "tint": TINTS[k], "draw": _draw_ability.bind(k)})
	_pad_states()

func _pad_states() -> void:
	var p: Control = game.touch_pad
	if p == null:
		return
	for k in PAD_OF:
		if e.open_abilities.has(k):
			var a: float = e.active[k]
			p.set_state(PAD_OF[k], {"enabled": int(e.charges[k]) > 0 or a > 0.0, "fill": a / float(Rules.HOLD[k]) if a > 0.0 else -1.0,
				"sub": tr(ABILITY_NAMES[k]) + " " + str(e.charges[k])})

func _draw_ability(ci: CanvasItem, c: Vector2, r: float, a: float, k: String) -> void:
	var col := Color(1, 1, 1, a)
	var u := r / 40.0
	match k:
		"boost":
			for i in 2:
				ci.draw_polyline(PackedVector2Array([c + Vector2(-13, 4 - i * 13) * u, c + Vector2(0, -9 - i * 13) * u, c + Vector2(13, 4 - i * 13) * u]), col, 5.0 * u)
		"shield":
			var p := PackedVector2Array([Vector2(0, -20), Vector2(15, -14), Vector2(14, 2), Vector2(0, 14), Vector2(-14, 2), Vector2(-15, -14), Vector2(0, -20)])
			for i in p.size():
				p[i] = c + p[i] * u
			ci.draw_polyline(p, col, 4.5 * u)
		"hover":
			ci.draw_line(c + Vector2(-15, -10) * u, c + Vector2(15, -10) * u, col, 6.0 * u)
			for x in [-9, 0, 9]:
				ci.draw_line(c + Vector2(x, 0) * u, c + Vector2(x, 9) * u, col, 4.0 * u)

# ---------- sound ----------

func _sound(id: String, db: float = -4.0, pitch: float = 1.0) -> void:
	SoundLib.play(self, id, db, "game", pitch)

func _buzz(ms: int) -> void:
	var s = get_node_or_null("/root/Settings")
	if s and s.has_method("buzz"):
		s.buzz(ms)

func _on_boom(kind: String, far: float) -> void:
	if started:
		_sound("scifi/low_frequency_explosion" if kind == "bolt" else "scifi/explosion_crunch", clampf(-4.0 - far / 60.0, -26.0, -4.0))

func _loop(k: String, id: String, on: bool, db: float, dt: float) -> void:
	if not _loops.has(k):
		if not on:
			return
		var pl := SoundLib.loop(self, id, db)
		pl.set_meta("db", pl.volume_db)
		pl.volume_db = -60.0
		_loops[k] = pl
	var p: AudioStreamPlayer = _loops[k]
	var want: float = p.get_meta("db") if on else -60.0
	p.volume_db = move_toward(p.volume_db, want, dt * (260.0 if on else 130.0))
	p.stream_paused = not on and p.volume_db <= -59.0

func _sounds(dt: float) -> void:
	var fly: bool = e.state == "flying"
	_loop("engine", "scifi/thruster_fire", fly and thrust_now and (e.fuel > 0.0 or mode == "race"), -12.0, dt)
	_loop("boost", "scifi/space_engine_large", fly and e.active.boost > 0.0, -8.0, dt)
	_loop("hum", "scifi/space_engine_low", fly and (e.active.shield > 0.0 or e.active.hover > 0.0), -16.0, dt)

func _quiet() -> void:
	for k in _loops:
		_loops[k].queue_free()
	_loops = {}

func _quiet_loops() -> void:
	for k in _loops:
		_loops[k].stream_paused = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:          # the kit's pause menu
		_quiet_loops()

# ---------- testing panel (owner 2026-12-30) ----------
# F9 on a PC, or 5 quick taps on the clock at the top. English only, like the other games' panels. Anything pressed
# marks the flights as DEV until the menus: no stars, credits, records or badges.

func _input(ev: InputEvent) -> void:
	if not started or not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var at: Vector2 = (make_input_local(ev) as InputEventMouseButton).position
	if absf(at.x - size.x / 2.0) > 110.0 or at.y > 90.0:
		return
	var now := Time.get_ticks_msec()
	_dev_taps.append(now)
	_dev_taps = _dev_taps.filter(func(x): return now - x < 2500)
	if _dev_taps.size() >= 5:
		_dev_taps.clear()
		toggle_dev()

func toggle_dev() -> void:
	if e == null or not (started or card.visible):
		return
	if dev_box == null:
		_build_dev()
	else:
		dev_box.visible = not dev_box.visible
	if not dev_box.visible:
		_dev_frozen = false            # nothing stays frozen behind a closed panel
	_dev_words()

func _build_dev() -> void:
	dev_box = PanelContainer.new()
	dev_box.name = "Dev"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.02, 0.05, 0.86)
	sb.border_color = Color("ff4f9a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	dev_box.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	dev_box.add_child(col)
	var head := Label.new()
	head.text = "DEV (F9) · nothing counts"
	head.add_theme_font_size_override("font_size", 18)
	col.add_child(head)
	var grid := GridContainer.new()
	grid.name = "Grid"
	col.add_child(grid)
	for q in [["Freeze", _dev_freeze], ["Slow", _dev_slower], ["Fuel full", _dev_fuel], ["Hull full", _dev_hull], ["Abilities +3", _dev_charges], ["God", _dev_godly],
			["‹ Mission", _dev_go.bind(-1)], ["Skip mission ›", _dev_go.bind(1)], ["‹ World", _dev_go.bind(-8)], ["World ›", _dev_go.bind(8)],
			["To the goal", _dev_goal], ["Again", restart], ["Win", _dev_end.bind(true)], ["Crash", _dev_end.bind(false)]]:
		var b := Button.new()
		b.name = str(q[0]).validate_node_name()
		b.text = q[0]
		b.flat = true                  # STANDARDS §19f: words in one panel
		b.custom_minimum_size = Vector2(136, 46)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_dev_do.bind(q[1]))
		grid.add_child(b)
		_dev_marks[q[0]] = b
	game.add_child(dev_box)            # over the pad and the result card, under the kit
	game.move_child(dev_box, card.get_index() + 1)
	_dev_fit()

## A tall window: two columns under the readouts; a wide one: four, so that it ends above the bottom.
func _dev_fit() -> void:
	if dev_box == null:
		return
	(dev_box.find_child("Grid", true, false) as GridContainer).columns = 4 if size.x > size.y else 2
	dev_box.reset_size()
	dev_box.position = Vector2(14, 316)

func _dev_do(what: Callable) -> void:
	dev = true
	hud.dev = true
	what.call()
	_dev_words()

func _dev_words() -> void:
	for q in [["Freeze", _dev_frozen], ["Slow", _dev_slow], ["God", _dev_god]]:
		if _dev_marks.has(q[0]):
			_dev_marks[q[0]].text = q[0] + (": ON" if q[1] else ": off")

func _dev_freeze() -> void:
	_dev_frozen = started and not _dev_frozen

func _dev_slower() -> void:
	_dev_slow = not _dev_slow

func _dev_godly() -> void:
	_dev_god = not _dev_god
	e.god = _dev_god

func _dev_fuel() -> void:
	e.fuel = e.max_fuel()
	hud.queue_redraw()

func _dev_hull() -> void:
	e.hull = e.max_hull()
	hud.queue_redraw()

func _dev_charges() -> void:
	e.open_abilities = Rules.UNLOCKS.keys()
	for k in e.charges:
		e.charges[k] = int(e.charges[k]) + 3
	_pad_parts()

## So many missions on (8 = the next world); in the modes without missions: the next track, world or day.
func _dev_go(by: int) -> void:
	match mode:
		"race", "rescue": start(mode, posmod(level - 1 + 8 * signi(by), Rules.LEVELS) + 1)
		"daily": start(mode, posmod((seed_add + by) * 11, Rules.LEVELS) + 1, seed_add + by)
		_: start(mode, clampi((e.level if mode == "expedition" else level) + by, 1, Rules.LEVELS))

func _dev_flies() -> bool:
	return started and over_t <= 0.0 and next_t <= 0.0 and e.state == "flying"

func _dev_goal() -> void:
	var g: Dictionary = e.goal()
	if not _dev_flies() or g.is_empty():
		return
	e.docked = {}
	e.vel = Vector2.ZERO
	e.angle = 0.0
	e.pos = g.pos - Vector2(0, 110.0 if g.kind in ["pad", "person", "crate"] else 60.0)

func _dev_end(good: bool) -> void:
	if not _dev_flies():
		return
	_dev_frozen = false
	if good:
		e.state = "landed"
		e.soft = true
		e.last_pad = e.pads[e.goal_pad]
		_landed()
	else:
		e.state = "crashed"
		e.landers -= 1
		_crashed()

func _dev_card(good: bool) -> void:
	var on := mode == "campaign" and level < Rules.LEVELS
	_card = {"title": tr("Mission done") if good else tr("Crashed!"), "lines": "DEV · nothing counted", "good": good,
		"main": ["next", tr("NEXT")] if good and on else ["again", tr("TRY AGAIN")],
		"more": ([["again", tr("Again")]] if good and on else []) + [["home", tr("Home")]]}

# ---------- options ----------

func load_look(d: Dictionary) -> void:
	steady = bool(d.get("steady", true))
	hud.show_path = bool(d.get("path", true))
	graphics = clampi(int(d.get("graphics", 0)), 0, 2)

func look() -> Dictionary:
	return {"steady": steady, "path": hud.show_path, "graphics": graphics}

func add_options(body: Control) -> void:
	body.add_child(home.section("Steady flight"))
	body.add_child(home.choice_row(["On", "Off"], 0 if steady else 1, _on_steady))
	body.add_child(home.section("Flight path"))
	body.add_child(home.choice_row(["On", "Off"], 0 if hud.show_path else 1, _on_path))
	body.add_child(home.section("Graphics"))
	body.add_child(home.choice_row(["Auto", "Lighter", "Full"], graphics, _on_graphics))

func _on_steady(i: int) -> void:
	steady = i == 0
	if e:
		e.assist = steady
	game.save_look()

func _on_path(i: int) -> void:
	hud.show_path = i == 0
	game.save_look()

## Takes effect with the next map (the world is built for one level of detail).
func _on_graphics(i: int) -> void:
	graphics = i
	game.save_look()
	var q := _quality()
	if q == world.quality:
		World.set_port(port, q)
		return
	var old = world
	world = World.new()
	world.quality = q
	world.skull = old.skull
	world.skull_tex = old.skull_tex
	world.boom_heard = _on_boom
	world.menu = old.menu
	world.menu_at = old.menu_at
	world.picture = old.picture
	old.queue_free()
	port.add_child(world)
	World.set_port(port, q)
	hud.world = world
	if started:
		var c := _colors(paint)
		world.setup(e, c[2], c[3])
	else:
		_menu_map()

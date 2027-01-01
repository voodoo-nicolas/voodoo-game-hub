extends RefCounted

## Turned (3D): she feeds on strangers (owner 2026-12-28: "These people can serve as people we bite to feed, if we choose to become
## vampires"; the handoff: it is an attack, it has to go unnoticed, it has consequences, and to stop in time is possible but not easy).
## Only on the road of the three, once the city is hers. Who may be bitten says turned2_folk_data.gd ("bite"): never a child.
##
## From behind and not running, or asleep at home: A = Feed. The struggle itself is turned2_feed.gd. Whoever sees it shouts and runs,
## and for a day the constables know her face: one who sees her runs after her, and one who gets hold of her costs her Blood and hours.
## Whoever dies of it is gone (flag dead:<pid> = the hour it happened): the figure, the light in the window, the place at work. For three
## days; then they are back (owner 2027-01-01; turned2_folk.gd _returns). Whom the story kills stays dead: none of them can be bitten.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Data = preload("res://scripts/games/turned2/turned2_folk_data.gd")
const LINES := [["sH_422", 0.5], ["sH_423", 3.7], ["sH_424", 6.8], ["sH_425", 9.8]]
const KIN := ["parasol", "thin", "grey", "soldier", "devotee", "devotee_b", "devotee_c", "devotee_d"]        # they would not tell

var world                             # turned2_world.gd
var city                              # turned2_city.gd
var folk                              # turned2_folk.gd
var pid := ""                         # on whom she feeds just now
var who = null                        # their figure
var chaser = null                     # the constable who runs after her
var bodies: Array = []                # [figure, somebody has found it]
var _heard := {}                      # figure -> 0..1 how nearly they have heard her
var _aware := {}                      # figure -> seconds they go on knowing that she is there
var _runners: Array = []              # [figure, seconds]
var _look := 0.0
var _far := 0.0
var _side := 0.0
var _stuck := 0.0
var _seen_verb := ""
var _star_t := 6.0                    # seconds until she may tell herself again: not that one
var _woke := false                    # she has been caught: at home she says how she got away

func _init(p_world, p_city) -> void:
	world = p_world
	city = p_city
	folk = p_city.folk

func on() -> bool:
	return folk.on() and world.engine.path == "embrace"

func clear() -> void:
	pid = ""
	who = null
	chaser = null
	for b in bodies:                                            # (they are in nobody's list any more)
		if is_instance_valid(b[0]):
			b[0].queue_free()
	bodies = []
	_heard = {}
	_aware = {}
	_runners = []

func now() -> float:
	return world.clock.day * 24.0 + world.clock.hour

func wanted() -> bool:
	return on() and world.engine.wanted > now()

func thirsty() -> bool:
	return world.engine.blood < world.engine.max_blood * T.f("bite.full_frac")

func bitten(p: String) -> bool:
	for i in 3:
		if world.engine.has_flag("bit:%s:%d" % [p, world.clock.day - i]):
			return true
	return false

## Behind a door (the sewer has a roof too, but it is a street).
func _room() -> bool:
	return world.area.indoor and not world.area.under

func _dreams(n) -> bool:                                      # asleep in a room
	return n.has_meta("pid") and _room() and folk.asleep(n.get_meta("pid"))

## What A does with somebody: "" = nothing of mine, "feed", or "feed_seen" when somebody would see it.
func verb(n) -> String:
	if not on() or world.mode != "play" or not n.has_meta("pid") or not n.visible:
		return ""
	var p: String = n.get_meta("pid")
	if not Data.PEOPLE[p].get("bite", false) or not thirsty() or bitten(p):
		return ""
	if _room() and not Data.PLACES.has(world.area.id):
		return ""                                             # (in a shop, a reading room, the bar: no)
	var d: Vector3 = world.player.position - n.position
	d.y = 0.0
	if d.length() > T.f("bite.reach_m"):
		return ""
	if not _dreams(n) and (_aware.has(n) or n.ahead().dot(d.normalized()) > -0.12):
		return ""
	if _look <= 0.0 or _seen_verb == "":
		_seen_verb = "feed" if eyes_on(n.position, n).is_empty() else "feed_seen"
	return _seen_verb

## Who sees this point now? (Not she herself, not those who are like her.)
func eyes_on(p: Vector3, but = null) -> Array:
	var out: Array = []
	var far := T.f("bite.sees_dark_m") if city.dark() else T.f("bite.sees_m")
	for n in world._npcs:
		if n == but or not n.visible or n.id == "" or _dreams(n) or n.has_meta("pid") and n.get_meta("pid") in KIN:
			continue
		if sees(n, p + Vector3(0, 1.2, 0), far):
			out.append(n)
	return out

func sees(n, p: Vector3, far: float) -> bool:
	var d: Vector3 = p - n.position
	d.y = 0.0
	if d.length() > far or d.length() > 2.0 and n.ahead().dot(d.normalized()) < 0.25:
		return false
	var q := PhysicsRayQueryParameters3D.create(n.position + Vector3(0, 1.5, 0), p, 2)
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ---------------------------------------------------------------- the bite

func begin(n) -> void:
	pid = n.get_meta("pid")
	who = n
	folk._pinned[pid] = true
	world.halt()
	n.stop()
	n.who.look(Vector3.INF)
	world.player.face(n.position)
	world.save_game()
	if not eyes_on(n.position, n).is_empty():
		_seen(eyes_on(n.position, n)[0], false)
		return
	world.act2.feed.begin_on(n, LINES, _over)

func _over(lives: bool) -> void:
	var e = world.engine
	var n = who
	var p := pid
	who = null
	pid = ""
	e.set_flag("bit:%s:%d" % [p, world.clock.day])
	e.set_flag("fed_on_strangers")
	city._lines = []
	if lives:
		n.who.nod_to = Vector3(0.62, 0.05, 0.10)
		city._lines.append([Text.DIALOGUE["sH_426"], ""])
		city._lines.append([Text.DIALOGUE["sH_427"], ""])
		if _dreams(n):
			folk._pinned.erase(p)
		else:
			world._after(3.4, _comes_round.bind(n, p, str(world.area.id)))
	else:
		e.flags["dead:" + p] = now()
		e.set_flag("dead_on:%d" % world.clock.day)
		folk._pinned.erase(p)
		folk._figures.erase(p)
		world._npcs.erase(n)
		n.id = ""
		if n.seated:
			n.who.nod_to = Vector3(0.95, 0.10, 0.28)
			n.who.gasp = 0.0
		else:
			n.who.play("Death01", 0.25)
			n.who.frozen = true
		bodies.append([n, _room()])
		TSfx.play(world, "cloth", -6.0, 0.7)
		city._lines.append([Text.DIALOGUE["sH_429"], ""])
		city._lines.append([Text.DIALOGUE["sH_430"], ""])
	world.stat_event.emit("fed")
	world.save_game()

func _comes_round(n, p: String, place: String) -> void:
	if place != str(world.area.id) or not is_instance_valid(n):
		return
	n.who.nod_to = Vector3.ZERO
	folk._pinned.erase(p)
	_aware[n] = 9.0
	if n.visible and world.mode == "play" and not world.hud.caption_busy():
		n.talk_to(world.player.position, 2.6)
		world.hud.say(Text.DIALOGUE["sH_428"], "speech", Text.SPEAKERS.get(p, Text.SPEAKERS.get(folk.id_of(p), "")))

## Somebody has seen it.
func _seen(n, drank: bool) -> void:
	var v = who
	if world.act2.feed.on:
		world.act2.feed.let_go()
	if v != null:
		if drank:
			world.engine.set_flag("bit:%s:%d" % [pid, world.clock.day])
		_aware[v] = 30.0
		folk._pinned.erase(pid)
	who = null
	pid = ""
	_alarm(n, "sH_433", true)

func _alarm(n, line: String, her: bool) -> void:
	city._lines = []
	world.hud.clear_caption()
	var law: bool = n.id == "constable"
	world.hud.say(Text.DIALOGUE["sH_435" if law and her else line], "speech", Text.SPEAKERS.get(n.get_meta("pid", ""), Text.SPEAKERS.get(n.id, "")))
	TSfx.play(world, "whistle", -5.0 if law else -14.0)
	if her:
		world.engine.wanted = now() + T.f("bite.wanted_h")
		city._lines.append([Text.DIALOGUE["sH_434"], ""])
	if law and her:
		_chase(n)
	elif n.has_meta("pid") and not _room() and not n.seated:
		folk._pinned[n.get_meta("pid")] = true
		_runners.append([n, 0.0])
	world.save_game()

# ---------------------------------------------------------------- the law

func _chase(n) -> void:
	if chaser != null or not n.has_meta("pid"):
		return
	chaser = n
	folk._pinned[n.get_meta("pid")] = true
	n.who.idle_clip = "Idle_Loop"
	_far = 0.0
	_stuck = 0.0

## Runs towards or away; what stands in the way is gone round.
func _run(n, dir: Vector3, v: float, dt: float) -> void:
	dir.y = 0.0
	if _side > 0.0:
		_side -= dt
		dir = dir.rotated(Vector3.UP, 1.1 * n.get_meta("round", 1.0))
	n.step(dir.normalized() * v, dt)
	n.face_dir(dir, dt, 9.0)
	n.who.walk_at(n.speed)
	_stuck = _stuck + dt if n.speed < v * 0.35 else 0.0
	if _stuck > 0.35:
		_stuck = 0.0
		_side = 0.7
		n.set_meta("round", -float(n.get_meta("round", 1.0)))

func _caught() -> void:
	var e = world.engine
	chaser = null
	e.wanted = 0.0
	e.blood *= 1.0 - T.f("bite.caught_blood_frac")
	world.halt()
	TSfx.play(world, "whistle", -4.0)
	TSfx.play(world, "cloth", -2.0, 0.8)
	world.clock.skip_to(fposmod(world.clock.hour + T.f("bite.caught_h"), 24.0))
	_woke = true
	var to: Array = city.shelters.home()
	world._go_area(to[0], to[1], true)

func _law(dt: float) -> void:
	var e = world.engine
	if e.wanted > 0.0 and e.wanted <= now():
		e.wanted = 0.0
		city._lines.append([Text.DIALOGUE["sH_438"], ""])
	var her: Vector3 = world.player.position
	if chaser == null:
		if _look <= 0.0 and wanted() and world.mode == "play" and not _room():
			for n in world._npcs:
				if n.id == "constable" and n.visible and sees(n, her + Vector3(0, 1.3, 0), T.f("bite.law_sees_m") * (0.55 if e.sneaking else 1.0) * (T.f("shelter.law_k") if city.shelters.rested("sleeper") else 1.0)):
					_alarm(n, "sH_435", true)
					return
		return
	if not is_instance_valid(chaser) or not chaser.visible:
		chaser = null
		return
	var d: Vector3 = her - chaser.position
	d.y = 0.0
	if world.mode != "play":
		chaser.stop()
		return
	if d.length() < T.f("bite.grab_m"):
		_caught()
		return
	_far = _far + dt if d.length() > T.f("bite.lost_m") or not sees(chaser, her + Vector3(0, 1.3, 0), 60.0) else maxf(0.0, _far - dt)
	if _far > T.f("bite.lost_s"):
		city._lines.append([Text.DIALOGUE["sH_436"], ""])
		_runners.append([chaser, 99.0])
		chaser = null
		return
	_run(chaser, d, T.f("bite.law_speed"), dt)

# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	if not on() or world.area == null or world.player == null:
		return
	if _woke and world.mode == "play" and world.area.id == city.shelters.home()[0]:
		_woke = false
		city._lines = []
		world.hud.clear_caption()
		world.hud.say(Text.DIALOGUE["sH_437"], "inner", "", 7.0)
	_look -= dt
	var fresh := _look <= 0.0
	if world.mode in ["play", "feed"]:
		_law(dt)
	if who != null and fresh:
		var by := eyes_on(who.position, who)
		if not by.is_empty():
			_seen(by[0], world.act2.feed._t > 1.0)
	for b in bodies:
		if fresh and not b[1] and is_instance_valid(b[0]) and world.mode == "play":
			var by := eyes_on(b[0].position)
			if not by.is_empty():
				b[1] = true
				_alarm(by[0], "sH_431", sees(by[0], world.player.position + Vector3(0, 1.3, 0), 11.0))
	for r in _runners.duplicate():
		var n = r[0]
		if not is_instance_valid(n) or not n.visible:
			_runners.erase(r)
			continue
		var away: Vector3 = n.position - world.player.position
		if r[1] < 90.0 and world.mode == "play":
			r[1] += dt
			_run(n, away, 3.6, dt)
		else:
			n.stop()
		# out of the picture, he is let go: his own day has him back
		if (r[1] > 3.0 or r[1] >= 90.0) and (away.length() > 30.0 or away.length() > 5.0 and not world.rig.cam.is_position_in_frustum(n.position + Vector3(0, 1.0, 0))):
			_runners.erase(r)
			folk._pinned.erase(n.get_meta("pid"))
			folk._legs.erase(n.get_meta("pid"))
			city._show(n, false)
	_listen(dt)
	_not_that_one(dt)
	if fresh:
		_look = 0.25
		_seen_verb = ""

## They hear her: at once when she runs, slowly when she walks close behind them, hardly at all when she sneaks.
func _listen(dt: float) -> void:
	for n in _aware.keys():
		_aware[n] -= dt
		if _aware[n] <= 0.0 or not is_instance_valid(n):
			_aware.erase(n)
	if world.mode != "play" or _room() or not thirsty():
		return
	var v: float = world._vel
	for n in world._npcs:
		if not n.visible or not n.has_meta("pid") or _aware.has(n) or not Data.PEOPLE[n.get_meta("pid")].get("bite", false):
			continue
		var d: float = n.position.distance_to(world.player.position)
		var k := -0.35
		if v > 2.4 and d < T.f("bite.hears_run_m"):
			k = 1.6
		elif v > 0.3 and d < T.f("bite.hears_walk_m"):
			k = 0.10 if world.engine.sneaking else 0.42
			if city.shelters.rested("loft"):
				k *= T.f("shelter.quiet_k")
		var h := clampf(float(_heard.get(n, 0.0)) + k * dt, 0.0, 1.0)
		_heard[n] = h
		if h >= 1.0:
			_heard[n] = 0.0
			_aware[n] = 12.0
			n.talk_to(world.player.position, 2.2)
			if not world.hud.caption_busy() and city._lines.is_empty():
				world.hud.say(Text.DIALOGUE["sH_432"], "speech", Text.SPEAKERS.get(n.get_meta("pid"), Text.SPEAKERS.get(n.id, "")))

## Behind somebody with a star over them, and thirsty: she tells herself.
func _not_that_one(dt: float) -> void:
	_star_t -= dt
	if _star_t > 0.0 or _look > 0.0 or world.mode != "play" or not thirsty() or not city._lines.is_empty() or world.hud.caption_busy():
		return
	for n in world._npcs:
		if not n.visible or n.id == "" or city.marks.of(n) != "star":
			continue
		var d: Vector3 = world.player.position - n.position
		d.y = 0.0
		if d.length() < T.f("bite.reach_m") and n.ahead().dot(d.normalized()) < -0.3:
			_star_t = T.f("bite.star_again_s")
			world.hud.say(Text.DIALOGUE["sV_11"])
			return

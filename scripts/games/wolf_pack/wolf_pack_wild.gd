extends RefCounted

## Stonewater's open world, the wild side (2026-12-16, owner: "make sure to add in dangers for the wolf, like bears
## and humans"; "humans are more active during the day, and less at night"; "add in weather of all types";
## "collectables, to help furnish the den, with related miniquests").
## Pure data, headless-testable; the engine (wolf_pack_engine.gd) owns one in the open world and steps it.
## - Bears: roam by day, sleep in their den at night; a wolf too close gets a warning (the bear stands up), then a
##   charge and swipes. Bitten enough (the pack helps) a bear gives up and lumbers home until the next dawn.
##   A bear also eats the berries off the bushes near its den.
## - People: hunters walk the road by day with rifles (a seen wolf is aimed at, then shot), sit at their camp at
##   dusk and sleep at night; the farmers work the fields, the woodsman chops wood; both shout when a wolf comes
##   near the farm or the cabin, and the farm's alarm calls the hunters. Wolves never bite people.
## - Farm dogs: guard the farm, bark, chase and nip; bitten enough they run home.
## - Weather: clear, cloudy, fog, rain, storm (and snow / blizzard where snow lies); wind turns slowly. Fog and rain
##   hide a wolf (from prey and people), a storm sends the people indoors; the wind carries a wolf's smell to prey.
## - The den's things: eight things to carry home, asked for by Ash one by one.

const Data = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")

# ---------- bears ----------
const BEARS := {"black": {"name": "Black Bear", "hp": 260.0, "swipe": 20.0, "speed": 640.0, "size": 1.0},
	"grizzly": {"name": "Grizzly", "hp": 360.0, "swipe": 28.0, "speed": 700.0, "size": 1.25}}
const BEAR_SEE := 620.0          # a wolf this close gets the warning (sneaking: half)
const BEAR_WARN := 1.3           # seconds standing up, huffing
const BEAR_CHARGE := 7.0         # longest charge
const BEAR_LEAVE := 1300.0       # a wolf further than this: the bear gives up
const BEAR_REACH := 110.0
const BEAR_GIVE := 0.35          # bitten down to this share of its health, a bear goes home
const BEAR_ROAM := 1400.0
# ---------- people ----------
const HUNTER_SEE := 1500.0
const HUNTER_AIM := 1.5          # seconds of aiming before the shot (the warning)
const HUNTER_RELOAD := 3.5
const HUNTER_DMG := 30.0
const SHOUT_AT := 950.0          # a farmer / the woodsman shouts at a wolf this close (by day)
const ALARM_SECS := 100.0
const WALK := 150.0
const RUN := 330.0
# ---------- dogs ----------
const DOG_HP := 70.0
const DOG_SEE := 800.0
const DOG_LEASH := 2000.0
const DOG_SPEED := 900.0
# ---------- weather ----------
const WX := ["clear", "cloudy", "fog", "rain", "storm"]

var e                              # the engine
var bears: Array = []              # {id, kind, p, v, den, hp, max_hp, mode, t, wander, cd, face, warned}
var people: Array = []             # {id, role, look, p, v, face, home, route, ri, mode, t, seen, aim_t, cd, act}
var dogs: Array = []               # {id, p, v, home, hp, mode, t, bite_t, wander}
var alarm_t: float = 0.0
var alarm_p := Vector2.ZERO
var bears_off: int = 0             # bears driven off (ever, this world)
var shots: Array = []              # [from, to, age] the game draws muzzle flashes
var wx := "clear"
var wx_t: float = 140.0            # seconds until the weather turns
var wx_k: float = 0.0              # 0..1: how far the current weather has come in (for the look)
var wind := Vector2.RIGHT          # direction the wind blows to (unit)
var wind_k: float = 0.35           # 0..1 strength
var _wind_a: float = 0.0
var flash: float = 0.0             # lightning, 1 -> 0
var _bolt_t: float = 8.0
var seen_wx := {}                  # kinds of weather seen
var things: Array = []             # {id, name, p, region, ask, state: 0 lying, 1 carried, 2 home}
var carrying := ""
var things_home: int = 0
var _shout_cd: float = 0.0
var _bark_cd: float = 0.0
var _warn_cd: float = 0.0

func setup(engine, map_d: Dictionary) -> void:
	e = engine
	bears.clear()
	var bi := 0
	for bd in map_d.get("bears", []):
		var kd: Dictionary = BEARS[str(bd.kind)]
		var den_p: Vector2 = e.terrain.dry_spot(bd.den)
		bears.append({"id": bi, "kind": str(bd.kind), "p": den_p, "v": Vector2.ZERO, "den": den_p, "hp": float(kd.hp),
			"max_hp": float(kd.hp), "mode": "roam", "t": 0.0, "wander": e.rng.randf() * TAU, "cd": 0.0, "face": Vector2.DOWN, "warned": false})
		bi += 1
	people.clear()
	var sl: Dictionary = map_d.get("south_land", {})
	var roads: Array = sl.get("road", [])
	var pi := 0
	for pd in map_d.get("people", []):
		var home: Vector2 = pd.home
		var route: Array = []
		match str(pd.role):
			"hunter":
				# The hunters walk the whole road, out and back (one starts from the far end).
				for rd in [roads[3], roads[0], roads[1], roads[2]] if roads.size() > 3 else roads:
					for q in rd:
						route.append(q)
				if pi % 2 == 1:
					route.reverse()
			"farmer":
				for fr in sl.get("fields", []):
					var r2 := fr as Rect2
					route.append(r2.position + r2.size * Vector2(0.25, 0.3))
					route.append(r2.position + r2.size * Vector2(0.75, 0.7))
				route.append(home + Vector2(900, 700))
			_:
				route = [home + Vector2(700, -350), home + Vector2(1100, 150)]
		people.append({"id": pi, "role": str(pd.role), "look": str(pd.look), "p": e.terrain.dry_spot(home + Vector2(80 * pi, 60)),
			"v": Vector2.ZERO, "face": Vector2.DOWN, "home": home, "route": route, "ri": (pi * 3) % maxi(1, route.size()),
			"mode": "work", "t": 0.0, "seen": 0.0, "aim_t": 0.0, "cd": 0.0, "act": "idle"})
		pi += 1
	dogs.clear()
	var di := 0
	for dp in map_d.get("dogs", []):
		dogs.append({"id": di, "p": e.terrain.dry_spot(dp), "v": Vector2.ZERO, "home": dp, "hp": DOG_HP, "mode": "guard",
			"t": 0.0, "bite_t": 0.0, "wander": e.rng.randf() * TAU})
		di += 1
	things.clear()
	for td in map_d.get("den_things", []):
		things.append({"id": str(td.id), "name": str(td.name), "p": e.terrain.dry_spot(td.at), "region": str(td.get("region", "")),
			"ask": str(td.get("ask", "")), "state": 0})
	carrying = ""
	things_home = 0
	alarm_t = 0.0
	bears_off = 0
	wx = "clear"
	wx_t = 140.0
	wx_k = 1.0
	seen_wx = {"clear": true}

# ---------- time of day ----------

func day() -> bool:
	return e.clock > 0.03 and e.clock < 0.6

func dusk() -> bool:
	return e.clock >= 0.6 and e.clock < 0.7

# ---------- step ----------

func step(delta: float, ev: Array) -> void:
	_shout_cd = maxf(0.0, _shout_cd - delta)
	_bark_cd = maxf(0.0, _bark_cd - delta)
	_warn_cd = maxf(0.0, _warn_cd - delta)
	alarm_t = maxf(0.0, alarm_t - delta)
	if not day() and not dusk():
		alarm_t = 0.0
	flash = maxf(0.0, flash - delta * 2.5)
	for s in shots:
		s[2] += delta
	shots = shots.filter(func(s): return s[2] < 0.6)
	_weather(delta, ev)
	_bears(delta, ev)
	_people(delta, ev)
	_dogs(delta, ev)
	_things(ev)

## Hide factor for the hero against eyes (people, bears): sneaking, cover, the weather and the dark.
func _hidden() -> float:
	var k := 1.0
	if e.sneaking:
		k *= 0.42
	if e.terrain != null:
		k *= 1.0 - 0.5 * clampf(e.terrain.forest_at(e.hero.p) * 1.4, 0.0, 1.0)
	k *= {"fog": 0.4, "rain": 0.7, "storm": 0.5}.get(wx, 1.0)
	if dusk():
		k *= 0.7
	if e.is_night():
		k *= 0.35
	return k

# ---------- bears ----------

func _bears(delta: float, ev: Array) -> void:
	var h: Dictionary = e.hero
	for b in bears:
		var kd: Dictionary = BEARS[b.kind]
		b.cd = maxf(0.0, float(b.cd) - delta)
		b.t = float(b.t) + delta
		var to_h: Vector2 = (h.p as Vector2) - (b.p as Vector2)
		var d: float = to_h.length()
		var asleep_time: bool = e.is_night() or e.clock < 0.02
		var want := Vector2.ZERO
		match str(b.mode):
			"sleep":
				if not asleep_time:
					b.mode = "roam"
				elif d < 230.0 and h.down_t <= 0.0:
					b.mode = "charge"   # woken: no warning
					b.t = 0.0
					ev.append(["bear_wake", b.p, kd.name])
			"roam":
				if asleep_time:
					var home: Vector2 = (b.den as Vector2) - (b.p as Vector2)
					if home.length() > 60.0:
						want = home.normalized() * 240.0
					else:
						b.mode = "sleep"
				else:
					b.wander = float(b.wander) + e.rng.randf_range(-0.8, 0.8) * delta
					want = Vector2.RIGHT.rotated(float(b.wander)) * 70.0
					# A bear eats the berries round its den.
					for bb in e.berries:
						if int(bb.n) > 0 and (bb.p as Vector2).distance_to(b.den) < 2400.0:
							var tb: Vector2 = (bb.p as Vector2) - (b.p as Vector2)
							if tb.length() > 120.0:
								want = tb.normalized() * 110.0
							elif b.t > 6.0:
								b.t = 0.0
								bb.n = int(bb.n) - 1
							break
					var back: Vector2 = (b.den as Vector2) - (b.p as Vector2)
					if back.length() > BEAR_ROAM:
						want += back.normalized() * 90.0
				var see: float = BEAR_SEE * (0.55 if e.sneaking else 1.0)
				if d < see and h.down_t <= 0.0 and not asleep_time:
					b.mode = "warn"
					b.t = 0.0
					if _warn_cd <= 0.0:
						_warn_cd = 6.0
						ev.append(["bear_warn", b.p, kd.name])
			"warn":
				b.face = to_h.normalized() if d > 1.0 else b.face
				if b.t >= BEAR_WARN:
					if d < BEAR_SEE * 0.85 and h.down_t <= 0.0:
						b.mode = "charge"
						b.t = 0.0
						ev.append(["bear_charge", b.p, kd.name])
					else:
						b.mode = "roam"
			"charge":
				if h.down_t > 0.0 or d > BEAR_LEAVE or b.t > BEAR_CHARGE:
					b.mode = "roam"
					b.t = 0.0
				else:
					want = to_h.normalized() * float(kd.speed) * e.ground_speed(b.p)
					b.face = to_h.normalized()
					if d < BEAR_REACH and b.cd <= 0.0:
						b.cd = 1.6
						e._hurt_hero(float(kd.swipe), b.p, ev)
						ev.append(["bear_swipe", b.p])
					# A packmate beside the hero is fair game too.
					for w in e.pack:
						if w.down_t <= 0.0 and (w.p as Vector2).distance_to(b.p) < BEAR_REACH and b.cd <= 0.0:
							b.cd = 1.6
							e._hurt_wolf(w, float(kd.swipe) * 0.8, ev)
				# The pack piles in on a fighting bear.
				var biters := 0
				for w in e.pack:
					if w.down_t <= 0.0 and (w.p as Vector2).distance_to(b.p) < 200.0:
						biters += 1
				b.hp = float(b.hp) - 7.0 * biters * delta
			"leave":
				var away: Vector2 = (b.den as Vector2) - (b.p as Vector2)
				want = away.normalized() * 420.0 if away.length() > 80.0 else Vector2.ZERO
				if away.length() <= 80.0:
					b.mode = "sleep" if asleep_time else "calm"
			"calm":
				# Beaten: keeps to its den until the next dawn.
				pass
		if str(b.mode) in ["charge", "warn"] and float(b.hp) <= float(b.max_hp) * BEAR_GIVE:
			b.mode = "leave"
			bears_off += 1
			e.xp += 60
			e._train("strength", 30.0, ev)
			ev.append(["bear_off", b.p, kd.name])
		b.v = (b.v as Vector2).lerp(want, minf(1.0, delta * 5.0))
		if (b.v as Vector2).length() > 8.0 and str(b.mode) != "charge":
			b.face = (b.v as Vector2).normalized()
		b.p = e._move(b.p, b.v, delta, true)

## The hero bites at a bear or a dog in reach. True if it did.
func bite(power: float, ev: Array) -> bool:
	if e.hero_bite_t > 0.0:
		return false
	var hp: Vector2 = e.hero.p
	for b in bears:
		if str(b.mode) in ["roam", "warn", "charge", "sleep"] and (b.p as Vector2).distance_to(hp) < BEAR_REACH + 30.0:
			e.hero_bite_t = 0.55
			b.hp = float(b.hp) - power
			if str(b.mode) != "charge":
				b.mode = "charge"
				b.t = 0.0
				ev.append(["bear_charge", b.p, BEARS[b.kind].name])
			ev.append(["bite", b.p])
			return true
	for dg in dogs:
		if str(dg.mode) != "home" and (dg.p as Vector2).distance_to(hp) < 110.0:
			e.hero_bite_t = 0.55
			dg.hp = float(dg.hp) - power
			dg.v = ((dg.p as Vector2) - hp).normalized() * 300.0
			ev.append(["bite", dg.p])
			if float(dg.hp) <= DOG_HP * 0.3:
				dg.mode = "home"
				dg.t = 0.0
				ev.append(["dog_off", dg.p])
			return true
	return false

# ---------- people ----------

func _people(delta: float, ev: Array) -> void:
	var h: Dictionary = e.hero
	var hide := _hidden()
	var storm: bool = wx == "storm"
	for pp in people:
		pp.cd = maxf(0.0, float(pp.cd) - delta)
		var want := Vector2.ZERO
		var spd := WALK
		var home: Vector2 = pp.home
		var at_home: bool = (pp.p as Vector2).distance_to(home) < 140.0
		var out: bool = (day() or (dusk() and str(pp.role) == "hunter")) and not storm
		pp.act = "idle"
		if not out:
			# Evening and night (and storms): home. The hunters sit at their fire at dusk, then sleep.
			if not at_home:
				want = (home - (pp.p as Vector2)).normalized() * (RUN if e.is_night() or storm else WALK * 1.2)   # hurrying home in the dark
				pp.act = "walk"
				pp.mode = "home"
			else:
				pp.mode = "sleep" if e.is_night() else "rest"
				pp.act = "sit" if str(pp.role) == "hunter" and not e.is_night() else "inside"
				pp.seen = 0.0
				pp.aim_t = 0.0
		elif str(pp.role) == "hunter":
			var see: float = HUNTER_SEE * hide * (1.35 if alarm_t > 0.0 else 1.0)
			var d: float = (pp.p as Vector2).distance_to(h.p)
			var in_sight: bool = d < see and h.down_t <= 0.0 and float(e.terrain.water_at(h.p)) < 0.5
			if in_sight:
				pp.seen = minf(1.5, float(pp.seen) + delta * (1.8 if d < see * 0.5 else 1.0))
			else:
				pp.seen = maxf(0.0, float(pp.seen) - delta * 0.6)
			if float(pp.aim_t) > 0.0 or (float(pp.seen) >= 0.8 and float(pp.cd) <= 0.0):
				# Aiming: stands still, turns to the wolf; the game shows the warning line.
				if float(pp.aim_t) == 0.0:
					ev.append(["aim", pp.p])
				pp.aim_t = float(pp.aim_t) + delta
				pp.face = ((h.p as Vector2) - (pp.p as Vector2)).normalized()
				pp.act = "aim"
				pp.mode = "aim"
				if not in_sight and float(pp.seen) < 0.3:
					pp.aim_t = 0.0
					pp.mode = "patrol"
				elif float(pp.aim_t) >= HUNTER_AIM:
					pp.aim_t = 0.0
					pp.cd = HUNTER_RELOAD
					var hit: float = 0.8 if (h.v as Vector2).length() < 500.0 else 0.45
					shots.append([pp.p, h.p, 0.0])
					if in_sight and e.rng.randf() < hit:
						e._hurt_hero(HUNTER_DMG, pp.p, ev)
						ev.append(["shot", pp.p, true])
					else:
						ev.append(["shot", pp.p, false])
					# A shot scares every animal round the wolf.
					for a in e.herd:
						if a.alive and (a.p as Vector2).distance_to(h.p) < 1500.0:
							a.flee = true
			else:
				pp.mode = "patrol"
				var goal: Vector2
				if alarm_t > 0.0:
					goal = alarm_p
					spd = RUN
				else:
					var route: Array = pp.route
					goal = route[int(pp.ri) % route.size()] if route.size() > 0 else home
					if (pp.p as Vector2).distance_to(goal) < 120.0:
						pp.ri = (int(pp.ri) + 1) % maxi(1, route.size())
						pp.t = 0.0
				if float(pp.seen) > 0.2 and d > 380.0:
					goal = h.p   # walks toward what it glimpsed
				var tg: Vector2 = goal - (pp.p as Vector2)
				if tg.length() > 90.0:
					want = tg.normalized() * spd
					pp.act = "run" if spd > WALK else "walk"
		else:
			# Farmers and the woodsman: work their round, stop to work at each stop; shout at a wolf near.
			var route2: Array = pp.route
			var goal2: Vector2 = route2[int(pp.ri) % route2.size()] if route2.size() > 0 else home
			var tg2: Vector2 = goal2 - (pp.p as Vector2)
			if tg2.length() > 80.0:
				want = tg2.normalized() * WALK * 0.8
				pp.act = "walk"
				pp.t = 0.0
			else:
				pp.t = float(pp.t) + delta
				pp.act = "work"
				if float(pp.t) > 9.0:
					pp.ri = (int(pp.ri) + 1) % maxi(1, route2.size())
			var d2: float = (pp.p as Vector2).distance_to(h.p)
			if d2 < SHOUT_AT * maxf(0.45, hide) and h.down_t <= 0.0:
				pp.face = ((h.p as Vector2) - (pp.p as Vector2)).normalized()
				pp.act = "shout"
				want = Vector2.ZERO
				if _shout_cd <= 0.0:
					_shout_cd = 10.0
					raise_alarm(h.p, ev, "shout")
		pp.v = (pp.v as Vector2).lerp(want, minf(1.0, delta * 6.0))
		if (pp.v as Vector2).length() > 10.0 and str(pp.act) != "aim":
			pp.face = (pp.v as Vector2).normalized()
		pp.p = e._move(pp.p, pp.v, delta, false)

## The farm is up in arms: the hunters come running to p until it calms down (or night falls).
func raise_alarm(p: Vector2, ev: Array, why: String) -> void:
	if not (day() or dusk()):
		return
	alarm_t = ALARM_SECS
	alarm_p = p
	ev.append(["alarm_people", p, why])

## The engine tells us an animal died: a farm animal raises the alarm.
func on_kill(a: Dictionary, ev: Array) -> void:
	if bool((Data.SPECIES[a.sp] as Dictionary).get("farm", false)):
		raise_alarm(a.p, ev, "farm")

# ---------- dogs ----------

func _dogs(delta: float, ev: Array) -> void:
	var h: Dictionary = e.hero
	for dg in dogs:
		dg.bite_t = maxf(0.0, float(dg.bite_t) - delta)
		dg.t = float(dg.t) + delta
		var want := Vector2.ZERO
		var home: Vector2 = dg.home
		var d: float = (dg.p as Vector2).distance_to(h.p)
		var see: float = DOG_SEE * (0.35 if e.is_night() else 1.0) * (0.7 if e.sneaking else 1.0)
		match str(dg.mode):
			"home":
				var th: Vector2 = home - (dg.p as Vector2)
				want = th.normalized() * DOG_SPEED * 0.6 if th.length() > 80.0 else Vector2.ZERO
				dg.hp = minf(DOG_HP, float(dg.hp) + delta * 0.8)
				if float(dg.t) > 60.0 and float(dg.hp) >= DOG_HP * 0.9:
					dg.mode = "guard"
			"guard":
				dg.wander = float(dg.wander) + e.rng.randf_range(-1.5, 1.5) * delta
				want = Vector2.RIGHT.rotated(float(dg.wander)) * (60.0 if not e.is_night() else 0.0)
				var back: Vector2 = home - (dg.p as Vector2)
				if back.length() > 500.0:
					want += back.normalized() * 120.0
				if d < see and h.down_t <= 0.0 and (h.p as Vector2).distance_to(home) < DOG_LEASH:
					dg.mode = "chase"
					if _bark_cd <= 0.0:
						_bark_cd = 5.0
						ev.append(["bark", dg.p])
						raise_alarm(dg.p, ev, "bark")
			"chase":
				if h.down_t > 0.0 or (dg.p as Vector2).distance_to(home) > DOG_LEASH or d > see * 1.8:
					dg.mode = "guard"
				else:
					var to: Vector2 = (h.p as Vector2) - (dg.p as Vector2)
					want = to.normalized() * DOG_SPEED * e.ground_speed(dg.p) * minf(1.0, to.length() / 60.0)
					if d < 75.0 and float(dg.bite_t) <= 0.0:
						dg.bite_t = 1.0
						e._hurt_hero(8.0, dg.p, ev)
		dg.v = (dg.v as Vector2).lerp(want, minf(1.0, delta * 6.0))
		dg.p = e._move(dg.p, dg.v, delta, false)

# ---------- weather ----------

## The weather turns every few minutes. Fog likes dawn; storms come out of rain; on snow, rain falls as snow.
func _weather(delta: float, ev: Array) -> void:
	wx_t -= delta
	wx_k = minf(1.0, wx_k + delta / 12.0)
	if wx_t <= 0.0:
		var w := {"clear": 4.0, "cloudy": 3.0, "fog": 1.0, "rain": 2.0, "storm": 0.0}
		if e.clock > 0.9 or e.clock < 0.12:
			w.fog = 4.0
		if wx == "rain" or wx == "cloudy":
			w.storm = 1.2
		if wx == "storm":
			w.rain = 3.0
			w.storm = 0.0
		var total := 0.0
		for k in w:
			total += float(w[k])
		var r: float = e.rng.randf() * total
		var pick := "clear"
		for k in w:
			r -= float(w[k])
			if r <= 0.0:
				pick = k
				break
		set_weather(pick, ev)
	# The wind turns slowly; it blows harder on the open steppe and in storms.
	_wind_a += e.rng.randf_range(-0.05, 0.05) * delta + delta * 0.004
	wind = Vector2.RIGHT.rotated(_wind_a)
	var base: float = {"clear": 0.3, "cloudy": 0.45, "fog": 0.08, "rain": 0.55, "storm": 1.0}.get(wx, 0.3)
	if e.region_at(e.hero.p) == "east":
		base = minf(1.0, base * 1.7 + 0.15)
	wind_k = lerpf(wind_k, base, minf(1.0, delta * 0.2))
	if wx == "storm":
		_bolt_t -= delta
		if _bolt_t <= 0.0:
			_bolt_t = e.rng.randf_range(6.0, 15.0)
			flash = 1.0
			ev.append(["thunder"])
	# What falls where the wolf stands: snow on snowy ground, else rain.
	var snowy: bool = e.terrain != null and float(e.terrain.snow_at(e.hero.p)) > 0.4
	var fall := ""
	match wx:
		"rain":
			fall = "snow" if snowy else "rain"
		"storm":
			fall = "blizzard" if snowy else "storm"
	if e.weather != fall:
		e.weather = fall
		if fall != "":
			seen_wx[fall] = true

func set_weather(kind: String, ev: Array) -> void:
	if kind == wx:
		wx_t = e.rng.randf_range(90.0, 200.0)
		return
	wx = kind
	wx_k = 0.0
	wx_t = e.rng.randf_range(110.0, 260.0) * (0.6 if kind == "storm" else 1.0)
	seen_wx[kind] = true
	ev.append(["weather", kind])

## How much further (or nearer) prey notices a wolf at wp: fog and rain hide it; the wind carries its smell.
const WX_ALERT := {"fog": 0.72, "rain": 0.86, "storm": 0.9}

func alert_k(prey_p: Vector2, wp: Vector2) -> float:
	var k: float = WX_ALERT.get(wx, 1.0)
	var dir := prey_p - wp
	if dir.length() > 1.0:
		k *= 1.0 + 0.45 * wind_k * wind.dot(dir.normalized())
	return k

# ---------- the den's things ----------

func _things(ev: Array) -> void:
	var h: Dictionary = e.hero
	if h.down_t > 0.0:
		return
	if carrying == "":
		for t in things:
			if int(t.state) == 0 and (t.p as Vector2).distance_to(h.p) < 170.0:
				t.state = 1
				carrying = str(t.id)
				ev.append(["pick", t.id, t.name])
				break
	elif (h.p as Vector2).distance_to(e.den) < 320.0:
		for t in things:
			if str(t.id) == carrying:
				t.state = 2
				things_home += 1
				e.xp += 25
				ev.append(["den_thing", t.id, t.name])
		carrying = ""

## The thing Ash asks for now: the first not yet home whose land is open. {} when none.
func asked() -> Dictionary:
	for t in things:
		if int(t.state) == 2:
			continue
		var rg: String = str(t.region)
		if rg == "" or bool(e.region(rg).get("open", false)):
			return t
	return {}

func thing(id: String) -> Dictionary:
	for t in things:
		if str(t.id) == id:
			return t
	return {}

## Dawn: beaten bears are back to full strength, chased dogs back on guard.
func dawn() -> void:
	for b in bears:
		b.hp = float(b.max_hp)
		if str(b.mode) in ["calm", "leave"]:
			b.mode = "sleep"
	for dg in dogs:
		dg.hp = DOG_HP
		dg.mode = "guard"

# ---------- save ----------

func to_dict() -> Dictionary:
	return {"bears": bears.map(func(b): return [b.p.x, b.p.y, b.hp, b.mode]),
		"dogs": dogs.map(func(dg): return [dg.p.x, dg.p.y, dg.hp, dg.mode]),
		"people": people.map(func(pp): return [pp.p.x, pp.p.y, pp.ri]),
		"things": things.map(func(t): return int(t.state)), "carrying": carrying, "things_home": things_home,
		"bears_off": bears_off, "wx": wx, "wx_t": wx_t, "wind_a": _wind_a, "seen_wx": seen_wx.keys(), "alarm_t": alarm_t,
		"alarm_p": [alarm_p.x, alarm_p.y]}

func from_dict(d: Dictionary) -> void:
	var bs: Array = d.get("bears", [])
	for i in mini(bs.size(), bears.size()):
		bears[i].p = Vector2(float(bs[i][0]), float(bs[i][1]))
		bears[i].hp = float(bs[i][2])
		bears[i].mode = str(bs[i][3]) if str(bs[i][3]) in ["roam", "sleep", "calm"] else "roam"
	var ds: Array = d.get("dogs", [])
	for i in mini(ds.size(), dogs.size()):
		dogs[i].p = Vector2(float(ds[i][0]), float(ds[i][1]))
		dogs[i].hp = float(ds[i][2])
		dogs[i].mode = str(ds[i][3]) if str(ds[i][3]) in ["guard", "home"] else "guard"
	var ps: Array = d.get("people", [])
	for i in mini(ps.size(), people.size()):
		people[i].p = Vector2(float(ps[i][0]), float(ps[i][1]))
		people[i].ri = int(ps[i][2])
	var ts: Array = d.get("things", [])
	for i in mini(ts.size(), things.size()):
		things[i].state = int(ts[i])
	carrying = str(d.get("carrying", ""))
	if carrying != "" and thing(carrying).is_empty():
		carrying = ""
	things_home = int(d.get("things_home", 0))
	bears_off = int(d.get("bears_off", 0))
	wx = str(d.get("wx", "clear")) if str(d.get("wx", "clear")) in WX else "clear"
	wx_t = float(d.get("wx_t", 140.0))
	wx_k = 1.0
	_wind_a = float(d.get("wind_a", 0.0))
	for k in d.get("seen_wx", []):
		seen_wx[str(k)] = true
	alarm_t = float(d.get("alarm_t", 0.0))
	var ap: Array = d.get("alarm_p", [0, 0])
	alarm_p = Vector2(float(ap[0]), float(ap[1]))

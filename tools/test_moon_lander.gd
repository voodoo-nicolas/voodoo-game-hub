extends SceneTree

## Moon Lander RELOADED: a test pilot flies every mission of the rules engine (no pictures, no saves).
## Proves each one can be finished, and measures the time behind the third star.
##   godot --headless --path . --script res://tools/test_moon_lander.gd -- [par] [from] [to]
## `up` gives it the upgrades a player has bought by the last worlds. It never dodges and uses no abilities.
## `lakes` checks only where lava and acid lie.
## `par` prints the PARS / RACE_PAR tables (hazards off, so a time is the way flown, not luck).

const E := preload("res://scripts/games/moon_lander/moon_lander_reloaded.gd")
const DT := 1.0 / 30.0

var owe := 0.0
var trace := false              # `trace`: every event of every flight
var _tick := 0
var _plan := []                 # what the pilot is doing, thought over ten times a second

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var par := a.has("par")
	trace = a.has("trace")
	if a.has("lakes"):              # only this part (seconds)
		quit(1 if _lakes() else 0)
		return
	var nums: Array = Array(a).filter(func(x): return x.is_valid_int())
	var from: int = int(nums[0]) if nums.size() > 0 else 1
	var to: int = int(nums[1]) if nums.size() > 1 else 64
	var bad := 0
	var extra := a.has("modes") or from == 1
	bad += _rules() if extra else 0
	var times: Array = []
	for lv in range(from, to + 1):
		var r := _best("campaign", lv, 0, par)
		times.append(int(ceil(r.t * 1.25 / 5.0)) * 5)
		if not r.ok:
			bad += 1
		print("%s %2d %-10s %-9s t=%.0f fuel=%.0f hull=%.0f tries=%d %s" % ["ok  " if r.ok else "FAIL", lv, r.world, r.mission, r.t, r.fuel, r.hull, r.tries, r.why])
	print("PARS ", times)
	if extra:
		var race: Array = []
		for w in 8:
			var r := _best("race", w * 8 + 3, 0, par)
			race.append(int(ceil(r.t * 1.12)))
			bad += 0 if r.ok else 1
			print("%s race %s t=%.0f %s" % ["ok  " if r.ok else "FAIL", r.world, r.t, r.why])
		print("RACE_PAR ", race)
		for d in 12:
			var r := _best("daily", (d * 11) % 64 + 1, 20260 + d, par)
			bad += 0 if r.ok else 1
			print("%s daily %s %s t=%.0f %s" % ["ok  " if r.ok else "FAIL", r.world, r.mission, r.t, r.why])
		for lv in [4, 20, 44, 60]:
			var n := 0
			for k in 3:
				n = maxi(n, _fly("rescue", lv, k, par, 300.0).saved)
			bad += 0 if n >= 3 else 1
			print("%s rescue run on level %d: %d people" % ["ok  " if n >= 3 else "FAIL", lv, n])
	print("RESULT ", "all good" if bad == 0 else "%d problem(s)" % bad)
	quit(1 if bad else 0)

func _expect(ok: bool, what: String) -> int:
	if not ok:
		print("FAIL rule: ", what)
	return 0 if ok else 1

func _rules() -> int:
	var bad := 0
	var e = E.new()
	e.prepare("campaign", 1)
	var t0: PackedVector2Array = e.terrain
	e.prepare("campaign", 1)
	bad += _expect(e.terrain == t0, "a level is the same map every time")
	bad += _expect(e.use("shield") and not e.use("shield"), "one charge is one use")
	e.hull = 100.0
	e._hurt(50.0, "test")
	bad += _expect(e.hull == 100.0, "the shield keeps the hull whole")
	e.active.shield = 0.0
	e.hurt_t = 0.0
	e._hurt(30.0, "test")
	bad += _expect(is_equal_approx(e.hull, 70.0), "a hit costs hull")
	e.hurt_t = 0.0
	e._hurt(80.0, "test")
	bad += _expect(e.state == "crashed", "no hull left is a crash")
	e.prepare("campaign", 1)
	e.open_abilities = []
	bad += _expect(not e.use("boost"), "a locked ability does nothing")
	e.prepare("campaign", 1)
	e.vel = Vector2(40, 60)
	e.open_abilities = ["hover"]
	e.use("hover")
	for i in 60:
		e.fly(DT, 0.0, false)
	bad += _expect(e.vel.length() < 1.0, "hover stops the lander")
	e.prepare("race", 3)
	e.gate_i = 2
	e.state = "crashed"
	e.next()
	bad += _expect(e.state == "flying" and e.gate_i == 2, "a race crash goes on from the last gate")
	# the first missions help: more fuel, hull and shields, less each mission
	var full := []
	for lv in [1, 3, 5, 8, 9]:
		e.prepare("campaign", lv)
		full.append([snappedf(e.fuel, 1.0), snappedf(e.hull, 1.0), int(e.charges.shield)])
	print("fuel, hull, shields on missions 1 3 5 8 9: ", full)
	bad += _expect(full[1][0] > 480.0 and full[1][1] == 150.0 and full[1][2] == 3 and full[2][2] == 2, "missions 1-3 have half as much again")
	bad += _expect(full[4][1] == 100.0 and full[4][2] == 1, "from mission 9 on it is as before")
	# meteors do not aim, and spare the bases half of the time
	for lv in [5, 28, 54]:
		e.prepare("campaign", lv)
		e.clock = 30.0
		var a: float = e.meteor_x(7)
		e.pos = Vector2(a + 900.0, 300.0)
		e.vel = Vector2(200, 0)
		bad += _expect(e.meteor_x(7) == a, "a meteor falls where it falls, wherever the lander is")
		var on := 0
		var plain := 0
		for n in 4000:
			on += int(e._on_base(e.meteor_x(n)))
			plain += int(e._on_base(e._meteor_roll(n, 0)))
		print("meteors on a base, level %d: %.1f%% (evenly spread: %.1f%%)" % [lv, on / 40.0, plain / 40.0])
		bad += _expect(on > plain * 0.4 and on < plain * 0.6, "half as many meteors on the bases")
	for lv in range(1, 65):
		e.prepare("campaign", lv)
		bad += _expect(e.pads.size() == 3, "level %d has three pads" % lv)
		if e.mission in ["rescue", "cargo"]:
			bad += _expect(e.zones.size() >= 1, "level %d has a place to go" % lv)
	return bad + _lakes()

## Lava and acid: never under or next to a pad or a person, and they cost hull (owner 2026-12-31).
func _lakes() -> int:
	var bad := 0
	var e = E.new()
	for q in [["campaign", 0], ["expedition", 0], ["rescue", 0], ["race", 0], ["daily", 20260], ["daily", 20263], ["daily", 20270]]:
		for lv in range(1, 129 if q[0] == "expedition" else 65):
			e.prepare(q[0], lv, "pioneer", {}, q[1])
			var hot: bool = e.world_index() in [3, 6]
			bad += _expect(hot == (e.lake_y > 0.0), "%s %d: lava / acid only on its own worlds" % [q[0], lv])
			if not hot:
				continue
			var n := 0
			for p in e.terrain:
				n += int(p.y > e.lake_y)
			var part: float = 100.0 * n / e.terrain.size()
			if q[0] == "campaign":
				print("level %d %-9s %-10s %4.1f%% under %s" % [lv, e.level_kind(), e.mission, part, e.liquid()])
			bad += _expect(part > 0.5 and part < 45.0, "%s %d: %.0f%% of the map under %s" % [q[0], lv, part, e.liquid()])
			for d in e.pads + e.zones:
				var x: float = d.x0 - 36.0
				while x <= d.x1 + 36.0:
					if not d.get("air", false) and x > 0.0 and x < e.size.x:
						bad += _expect(not e.wet(x), "%s %d: dry rock at %d round a pad or person" % [q[0], lv, int(x)])
					if x >= d.x0 and x <= d.x1 and not d.get("air", false):
						bad += _expect(absf(e.solid_at(x) - d.y) < 0.5, "%s %d: the deck is level" % [q[0], lv])
					x += 12.0
	# down into it: the hull goes, the engine gets it out again
	e.prepare("campaign", 30)
	e.vents = []
	e.meteor_every = 0.0
	var x := 0.0
	while not (e.wet(x - 40.0) and e.wet(x) and e.wet(x + 40.0)):
		x += 12.0
	e.pos = Vector2(x, e.lake_y - 40.0)
	e.vel = Vector2.ZERO
	for i in 60:
		e.fly(DT, 0.0, false)
	print("two seconds from just over the lava: hull %.0f, feet %.0f deep" % [e.hull, e.pos.y + e.LANDER_H - e.lake_y])
	bad += _expect(e.state == "flying" and e.hull < 80.0 and e.hull > 20.0 and e.in_lake, "lava eats the hull")
	var had: float = e.hull
	e.use("shield")
	for i in 30:
		e.fly(DT, 0.0, false)
	bad += _expect(e.hull == had, "the shield keeps lava off")
	e.active.shield = 0.0
	for i in 45:
		e.fly(DT, 0.0, true)
	bad += _expect(not e.in_lake and e.hull > 0.0, "the engine lifts it out")
	e.pos = Vector2(x, e.lake_y - 40.0)
	e.vel = Vector2.ZERO
	for i in 200:
		e.fly(DT, 0.0, false)
	bad += _expect(e.state in ["crashed", "over"], "staying in it is a crash")
	return bad

func _best(mode: String, lv: int, sd: int, calm: bool) -> Dictionary:
	var r := {}
	for k in 4:
		r = _fly(mode, lv, sd, calm, 240.0, k)
		r.tries = k + 1
		if r.ok:
			break
	return r

func _fly(mode: String, lv: int, sd: int, calm: bool, limit: float, style: int = 0) -> Dictionary:
	var e = E.new()
	e.prepare(mode, lv, "pioneer", {"tank": 3, "engine": 2, "legs": 3, "hull": 3} if OS.get_cmdline_user_args().has("up") else {}, sd)
	if calm:
		e.vents = []
		e.whirls = []
		e.meteor_every = 0.0
		e.bolt_every = 0.0
	owe = 0.0
	_plan = []
	var t := 0.0
	var why := ""
	while t < limit and e.state == "flying":
		var c := _pilot(e, style)
		var r: String = e.fly(DT, c[0], c[1])
		t += DT
		for ev in e.events:
			if trace and ev[0] != "hurt":
				print("   %5.1f fuel %3.0f x %4.0f  %s" % [t, e.fuel, e.pos.x, ev])
			if ev[0] == "hurt":
				why += "%s@%d " % [ev[2], int(t)]
		e.events.clear()
		if r == "crashed" and mode == "race" and e.state == "crashed":
			e.next()
	return {"ok": e.state == "landed", "t": e.flight_time, "fuel": e.fuel, "hull": e.hull, "world": e.world().name, "mission": e.mission,
		"saved": e.saved, "why": ("" if e.state == "landed" else e.state + " got %d/%d " % [e.got, e.need]) + why}

## [turn, thrust]
func _pilot(e, style: int) -> Array:
	_tick += 1
	if not e.docked.is_empty():
		var busy: bool = e.dock_t < 1.2 or (e.docked.has("mult") and e.fuel < e.max_fuel() * 0.95)
		_plan = []
		return [0.0, not busy]
	if _plan.is_empty() or _tick % 3 == 0:
		_plan = _think(e, style)
	owe = clampf(owe + float(_plan[1]), -1.0, 2.0)
	var fire := owe >= 1.0
	if fire:
		owe -= 1.0
	return [_plan[0], fire]

## [turn, how much of the engine]: over the ground in between to above the goal, then straight down.
func _think(e, style: int) -> Array:
	var g: Dictionary = e.goal()
	var to: Vector2 = g.pos
	var land: bool = g.kind in ["pad", "person", "crate"]
	if e.fuel < e.max_fuel() * (0.4 + 0.08 * style) and e.docked.is_empty() and e.mode != "race":     # low: the nearest pad or can first
		var near := absf(to.x - e.pos.x) if g.kind == "pad" else INF
		for p in e.pads:
			var c := (float(p.x0) + float(p.x1)) / 2.0
			if absf(c - e.pos.x) < near:
				near = absf(c - e.pos.x)
				to = Vector2(c, p.y)
				land = true
	var p: Vector2 = e.pos
	var dx := to.x - p.x
	var lead := 0.0
	for q in e.pads:
		if q.get("air", false) and absf(q.y - to.y) < 1.0:
			lead = q.vx
	var safe_y: float = e.top_between(minf(p.x, to.x) - 30.0, maxf(p.x, to.x) + 30.0) - (70.0 + 18.0 * style)
	var want := Vector2.ZERO
	var vmax := 120.0 - 12.0 * style
	want.x = clampf(dx * 0.75, -vmax, vmax) + lead
	if land:
		if absf(dx) < 26.0:
			var h: float = to.y - 18.0 - p.y
			want.y = clampf(h * 0.55 + 14.0, 16.0, 110.0)
			if h < 90.0:
				want.y = minf(want.y, 30.0)
		else:
			want.y = clampf((minf(safe_y, to.y - 70.0) - p.y) * 1.1, -90.0, 90.0)
	else:
		# straight through it at speed, over whatever stands in between
		var ty: float = to.y if absf(dx) < 110.0 else minf(safe_y, to.y)
		var way := Vector2(dx, ty - p.y)
		want = way.normalized() * clampf(way.length() * 1.3, 60.0, vmax)
	# never into the slope ahead
	if p.y > e.top_between(p.x - 40.0 + minf(0.0, e.vel.x * 0.9), p.x + 40.0 + maxf(0.0, e.vel.x * 0.9)) - 45.0 and not (land and absf(dx) < 26.0):
		want.y = -70.0
		want.x *= 0.25
	for w in e.wells:                 # round a gravity well, over or under it
		var off: Vector2 = p - w.pos
		if off.length() < 150.0 and not (land and absf(dx) < 26.0):
			want += off.normalized() * 150.0 * (1.0 - off.length() / 150.0) + Vector2(0, -40.0 if off.y < 40.0 else 25.0)
	var acc: Vector2 = (want - e.vel) * Vector2(1.6, 2.2)
	var push := Vector2(acc.x - e.wind_now(), acc.y - e.gravity())
	push.y = minf(push.y, -4.0)
	var lean := clampf(atan2(push.x, -push.y), -0.95, 0.95)
	if land and absf(dx) < 26.0 and to.y - p.y < 70.0:
		lean = clampf(lean, -0.18, 0.18)
	var part: float = push.length() / (70.0 * float(e.stats.thrust) * (0.82 if e.cargo > 0 else 1.0))
	# trouble close by: the shield
	var m: Dictionary = e.meteor()
	if not m.is_empty() and m.k > 0.3 and m.from.lerp(m.to, m.k).distance_to(p) < 130.0:
		e.use("shield")
	var b: Dictionary = e.bolt()
	if not b.is_empty() and b.k > 0.7 and absf(b.x - p.x) < 40.0:
		e.use("shield")
	for v in e.vents:
		if v.kind != "ice" and absf(v.x - p.x) < 60.0 and p.y > v.y - 260.0 and e.vent_power(v) > 0.2:
			e.use("shield")
	return [lean / 1.15, part]

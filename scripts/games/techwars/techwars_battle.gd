extends "res://scripts/games/techwars/techwars_engine.gd"

## TechWars: the rules of an online battle, 2 to 4 pilots, everyone against everyone. No nodes and no network here: what
## has to go out waits in net_out ([event, payload]), what comes in goes to net_in(). techwars_game.gd carries it.
## Every phone moves its own suit. The others are "pilot" entries in robots, moved by their messages ("k", 5 a second)
## and drawn on between them. Whoever shoots decides what is hit and sends the damage; whoever is hit takes it off and
## says who brought them down. Each message carries the sender's whole list of who downed them, so the tables of all
## phones agree again after a lost message. The judge (the first person still there) keeps the clock and ends the battle.

const GOAL := 10                 # this many take-downs win
const SECS := 300.0
const SEND := 0.2                # seconds between two messages
const SEND_HIT := 0.11           # ... when a hit is waiting to go out
const LAG := 0.06
const PVP := 0.40                # weapons are made for machines: pilots take this much of it
const HEAD := 1.5
const LIMB := 0.6
const BACK := 4.0                # seconds until you stand again
const SAFE := 2.5                # seconds nobody can hurt you after that
const GONE := 6.0                # silent this long: not there
const PAD_BACK := 25.0
const EVEN := 2                  # "Equal mechs": everyone has this many steps of everything

var me := 0                      # my seat, 0..3
var people := 2
var judge := 0
var left := SECS
var pilots := {}                 # seat -> what the last message said, and the robot that shows it
var downs := [0, 0, 0, 0]        # who brought me down, how often
var final: Array = []            # the judge's table: [take-downs, downs] a seat
var down_t := 0.0
var down_by := -1
var safe := SAFE
var pads: Array = []             # {p, t}: repair stations, t = seconds until it is full again
var net_out: Array = []
var _hits_out := {}              # seat -> damage that has not been sent yet
var _net_t := 0.0
var _last_hit := -1
var _dice := RandomNumberGenerator.new()

func begin_battle(p_zone: int, seed_: int, p_me: int, p_people: int, weapons: Array, p_kit: Dictionary, equal: bool) -> void:
	var k := p_kit.duplicate()
	if equal:
		for u in Data.UPGRADES:
			k[u.id] = EVEN
		k["build"] = Data.START_BUILD.duplicate()
		k["chips"] = {}
	k["crate"] = false
	begin(-1, p_zone, 1, seed_, weapons, k)
	mission = -2
	spec = {"z": p_zone, "type": "battle", "name": "Online battle", "waves": [], "par": 0, "brief": ""}
	me = p_me
	people = p_people
	_dice.randomize()
	pads.clear()
	drops.clear()
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		pads.append({"p": map.open_spot(Vector3(cos(a), 0, sin(a)) * 50.0, 0.0, 16.0, rng), "t": 0.0})
	var ring := []
	for i in 4:                                       # the same four places on every phone
		var a := i * TAU / 4.0 - 0.4
		ring.append(map.open_spot(Vector3(cos(a), 0, sin(a)) * 80.0, 0.0, 14.0, rng))
	_stand(ring[me % 4])
	safe = SAFE + 2.0

func _stand(at: Vector3) -> void:
	pos = at
	vel = Vector3.ZERO
	yaw = atan2(at.x, at.z)                           # looks at the middle
	pitch = 0.0
	hp = hp_max
	shield = shield_max
	energy = run_max
	fuel = jet_max
	ammo = ammo_max.duplicate()
	wasp = null
	over_t = 0.0
	heat = 0.0
	melted = false
	wait = [0.0, 0.0]
	safe = SAFE
	map.aim_flow(pos)

func _respawn() -> void:
	var best := pos
	var room := -1.0
	for i in 14:
		var p := map.open_spot(Vector3.ZERO, 5.0, 95.0, _dice)
		var d := 200.0
		for q in pilots.values():
			if q.robot != null and q.robot.state != "dead":
				d = minf(d, q.robot.pos.distance_to(p))
		if d > room:
			room = d
			best = p
	_stand(best)
	_ev.append({"e": "respawn"})

# ================================================================ the table

## Take-downs of a seat: counted where they hurt, in everybody's own list.
func kills_of(seat: int) -> int:
	if not final.is_empty():
		return int(final[seat][0])
	var n: int = downs[seat]
	for s in pilots:
		n += int(pilots[s].downs[seat])
	return n

func downs_of(seat: int) -> int:
	if not final.is_empty():
		return int(final[seat][1])
	var list: Array = downs if seat == me else (pilots[seat].downs if pilots.has(seat) else [0])
	var n := 0
	for x in list:
		n += int(x)
	return n

## Seats in order: most take-downs, then fewest times down.
func ranking() -> Array:
	var out := range(people)
	out.sort_custom(func(a, b):
		if kills_of(a) != kills_of(b):
			return kills_of(a) > kills_of(b)
		if downs_of(a) != downs_of(b):
			return downs_of(a) < downs_of(b)
		return a < b)
	return out

## First, alone or level with the first. A battle nobody scored in has no winner.
func is_winner(seat: int) -> bool:
	var top: int = ranking()[0]
	return kills_of(top) > 0 and kills_of(seat) == kills_of(top) and downs_of(seat) == downs_of(top)

func _finish_now() -> void:
	if final.is_empty():
		var list := []                                   # (kills_of reads final as soon as it holds something)
		for s in 4:
			list.append([kills_of(s), downs_of(s)] if s < people else [0, 0])
		final = list
	_end(is_winner(me), "battle")
	_net_t = 0.0

# ================================================================ every step

func step(dt: float) -> Array:
	if not over:
		left = maxf(0.0, left - dt)
		safe = maxf(0.0, safe - dt)
		if safe < SAFE and (trigger[0] or trigger[1]):
			safe = 0.0                                    # whoever shoots can be shot
		if hp <= 0.0:
			down_t -= dt
			if down_t <= 0.0:
				_respawn()
	for q in pilots.values():                            # (also while they are down and have no robot here)
		q.seen += dt
	for i in pads.size():
		pads[i].t = maxf(0.0, pads[i].t - dt)
		var there = _pad_drop(i)
		if pads[i].t <= 0.0 and there == null:
			drops.append({"p": pads[i].p, "t": 99.0, "pad": true, "i": i})
		elif there != null:
			there.t = 99.0
	var out := super.step(dt)
	for i in pads.size():
		if pads[i].t <= 0.0 and _pad_drop(i) == null:     # I took it
			pads[i].t = PAD_BACK
			net_out.append(["pad", {"i": i}])
	_net_t -= dt
	if _net_t <= 0.0 or not _hits_out.is_empty() and _net_t <= SEND - SEND_HIT:
		_net_t = SEND if not over else 1.0
		net_out.append(["k", _pack()])
	return out

func _pad_drop(i: int):
	for d in drops:
		if int(d.get("i", -1)) == i:
			return d
	return null

func _mission(_dt: float) -> void:
	if judge != me:
		return
	var done := left <= 0.0
	for s in people:
		done = done or kills_of(s) >= GOAL
	if done:
		_finish_now()

# ================================================================ what falls down
# Whoever brings a house, a bridge or a lamp down says so; everybody else lets the same one fall.

func _topple(i: int, d: Vector3) -> void:
	super._topple(i, d)
	if not _told:
		net_out.append(["fall", {"b": i, "x": int(d.x), "z": int(d.z)}])

func _push_post(i: int, push: Vector3) -> void:
	var was := falling.size()
	super._push_post(i, push)
	if falling.size() > was and not _told:
		net_out.append(["fall", {"p": i, "x": int(falling[-1].d.x), "z": int(falling[-1].d.z)}])

var _told := false               # this one came as a message

# ================================================================ hits

## Shot at a pilot: the damage goes to them; here it only shows.
func _harm(r: Dictionary, part: String, d: float, at: Vector3) -> void:
	if r.state == "dead" or over or not r.has("seat"):
		return
	var q: Dictionary = pilots[r.seat]
	if q.safe:
		_ev.append({"e": "spark", "p": at})
		return
	d *= PVP * (HEAD if part == "head" else (1.0 if part == "core" else LIMB)) * (1.0 + 0.06 * int(kit.get("optics", 0)))
	_hits_out[r.seat] = float(_hits_out.get(r.seat, 0.0)) + d
	r.hit_t = 0.0
	r.hp = maxf(1.0, r.hp - d)
	_ev.append({"e": "hit", "r": r, "part": part, "p": at, "d": d, "crit": part == "head"})

func _hurt(d: float, from: Vector3) -> void:
	if d <= 0.0 or hp <= 0.0 or safe > 0.0:            # the shots of others are only pictures here (damage 0)
		return
	super._hurt(d, from)

func _down() -> void:
	if _last_hit >= 0:
		downs[_last_hit] += 1
	down_by = _last_hit
	down_t = BACK
	trigger = [false, false]
	_ev.append({"e": "downed", "by": down_by})
	_net_t = 0.0                                      # everyone hears it at once

# ================================================================ messages

static func _r(v: float) -> float:
	return snappedf(v, 0.01)

func _pack() -> Dictionary:
	var fire := hp > 0.0 and not melted and not over
	var p := {"p": [_r(pos.x), _r(pos.y), _r(pos.z)], "v": [_r(vel.x), _r(vel.y if not on_ground else 0.0), _r(vel.z)], "y": _r(yaw), "t": _r(pitch), "h": _r(maxf(hp, 0.0) + (shield if hp > 0.0 else 0.0)), "m": _r(hp_max + shield_max),
		"f": (1 if fire and trigger[0] else 0) | (2 if fire and trigger[1] else 0) | (4 if jets else 0) | (8 if safe > 0.0 else 0) | (16 if hp <= 0.0 else 0), "w": [arms[0].id, arms[1].id], "b": Data.SLOTS.map(func(s): return kit.build[s]), "d": downs}
	if dash_t > 0.0:
		p.v = [_r(dash_dir.x * DASH), 0.0, _r(dash_dir.z * DASH)]
	if not _hits_out.is_empty():
		var x := []
		for s in _hits_out:
			x.append([s, _r(_hits_out[s])])
		p["x"] = x
		_hits_out.clear()
	if judge == me:
		p["l"] = _r(left)
		if over:
			p["o"] = final
	return p

static func _num(v) -> float:
	return float(v) if (v is float or v is int) and is_finite(float(v)) else 0.0

static func _vec(v) -> Vector3:
	if not (v is Array) or v.size() != 3:
		return Vector3.ZERO
	return Vector3(clampf(_num(v[0]), -130, 130), clampf(_num(v[1]), -130, 130), clampf(_num(v[2]), -130, 130))

func net_in(seat: int, event: String, p: Dictionary) -> void:
	if seat == me or seat < 0 or seat >= people:
		return
	if event == "pad":
		var i := int(_num(p.get("i", -1)))
		if i >= 0 and i < pads.size():
			pads[i].t = PAD_BACK
			drops.erase(_pad_drop(i))
		return
	if event == "fall":
		var d := Vector3(clampf(_num(p.get("x")), -1, 1), 0, clampf(_num(p.get("z")), -1, 1))
		if d.length() < 0.5:
			return
		_told = true
		if p.has("b"):
			var i := int(_num(p.b))
			if i >= 0 and i < map.boxes.size() and not map.boxes[i].gone and map.boxes[i].hp > 0.0 and map.boxes[i].hp < 1e8:
				_topple(i, Map.lean(d))
		elif p.has("p"):
			var i := int(_num(p.p))
			if i >= 0 and i < map.posts.size():
				_push_post(i, d)
		_told = false
		return
	if event != "k":
		return
	var first := not pilots.has(seat)
	if first:
		pilots[seat] = {"robot": null, "downs": [0, 0, 0, 0], "arms": [Data.WEAPONS[0], Data.WEAPONS[0]], "wait": [0.0, 0.0], "fire": [false, false]}
	var q: Dictionary = pilots[seat]
	q.pos = _vec(p.get("p"))
	q.vel = _vec(p.get("v"))
	q.yaw = _num(p.get("y"))
	q.pitch = clampf(_num(p.get("t")), -1.3, 1.3)
	q.seen = 0.0
	var f := int(_num(p.get("f")))
	q.fire = [f & 1 != 0, f & 2 != 0]
	q.jets = f & 4 != 0
	q.safe = f & 8 != 0
	if p.get("b") is Array and p.b.size() == 4:
		var made: Dictionary = Data.START_BUILD.duplicate()
		for i in 4:
			var part := Data.frame(str(p.b[i]))
			if not part.is_empty() and part.slot == Data.SLOTS[i]:
				made[part.slot] = part.id
		q["build"] = made
	if p.get("w") is Array and p.w.size() == 2:
		q.arms = [Data.weapon(str(p.w[0])), Data.weapon(str(p.w[1]))]
	var is_down := f & 16 != 0
	var r = q.robot
	if r == null and not is_down:                        # new here, or back on their feet
		r = _spawn("pilot", q.pos)
		r["seat"] = seat
		r["build"] = q.get("build", Data.START_BUILD)
		r["arms"] = [q.arms[0].id, q.arms[1].id]
		r.pos = q.pos
		r.yaw = q.yaw
		r.state = "walk"
		r.stun = 0.0
		q.robot = r
	if r != null:
		r.max = clampf(_num(p.get("m")), 50.0, 1000.0)
		r.hp = clampf(_num(p.get("h")), 1.0, r.max)
	# who brought them down
	if p.get("d") is Array and p.d.size() == 4:
		for s in 4:
			var n := int(_num(p.d[s]))
			if n > int(q.downs[s]) and not first and not over:
				_fell(seat, s)
			q.downs[s] = maxi(int(q.downs[s]), n)
	if is_down and q.robot != null:                      # (a take-down whose maker is unknown)
		q.robot.state = "dead"
		q.robot = null
	# what they hit me with
	if p.get("x") is Array and not over:
		for x in p.x:
			if x is Array and x.size() == 2 and int(_num(x[0])) == me:
				_last_hit = seat
				_hurt(clampf(_num(x[1]), 0.0, 400.0), q.pos + Vector3(0, 2.5, 0))
	if seat == judge:
		if p.has("l") and absf(_num(p.l) - left) > 0.4:
			left = clampf(_num(p.l), 0.0, SECS)
		if p.get("o") is Array and p.o.size() == 4 and not over:
			final.clear()
			for x in p.o:
				final.append([int(_num(x[0])), int(_num(x[1]))] if x is Array and x.size() == 2 else [0, 0])
			_finish_now()

## Pilot `seat` went down because of `by`.
func _fell(seat: int, by: int) -> void:
	var r = pilots[seat].robot
	if r == null:
		return
	r.state = "dead"
	r.hp = 0.0
	r.dead_t = 0.0
	pilots[seat].robot = null
	if by == me:
		kills += 1
		score += 100
		scrap += 30
		streak = streak + 1 if streak_t > 0.0 else 1
		streak_t = 8.0
		if mod == "siphon" and hp > 0.0:
			shield = minf(shield_max, shield + 18.0)
	_ev.append({"e": "kill", "r": r, "pay": 100 if by == me else 0, "p": middle(r), "by": by, "seat": seat})

func is_there(seat: int) -> bool:
	return seat == me or pilots.has(seat) and pilots[seat].seen < GONE

# ================================================================ the others on this phone

func _robot(r: Dictionary, dt: float) -> void:
	r.hit_t += dt
	if r.state == "dead":
		r.dead_t += dt
		if r.dead_t > 7.0:
			robots.erase(r)
		return
	if not r.has("seat"):
		return
	r.rammed = maxf(0.0, r.rammed - dt)
	var q: Dictionary = pilots[r.seat]
	if q.seen > GONE:                                    # their phone went quiet
		robots.erase(r)
		q.robot = null
		return
	var on := minf(q.seen + LAG, 0.45)
	var to: Vector3 = q.pos + q.vel * on
	to.y = maxf(to.y, map.floor_at(to.x, to.z, maxf(q.pos.y, 0.0) + 0.5))
	to = map.push_out(to, R, TALL)
	var was: Vector3 = r.pos
	r.pos = to if was.distance_to(to) > 14.0 else was.lerp(to, minf(1.0, 13.0 * dt))
	r.v = r.v.lerp((r.pos - was) / maxf(dt, 0.001), minf(1.0, 10.0 * dt)) if was.distance_to(to) <= 14.0 else Vector3.ZERO
	r.yaw = lerp_angle(r.yaw, q.yaw, minf(1.0, 14.0 * dt))
	r["pitch"] = lerpf(float(r.get("pitch", 0.0)), q.pitch, minf(1.0, 14.0 * dt))
	r["jets"] = q.jets
	r["safe"] = q.safe
	if (_slow + r.id) % 10 == 0:
		r.sees = map.sees(middle(r) + Vector3(0, 0.8, 0), eye())
	for i in 2:
		q.wait[i] = maxf(0.0, q.wait[i] - dt)
		if q.fire[i] and q.wait[i] <= 0.0 and q.seen < 0.6:
			_show_fire(r, q, i)

## What the others shoot is drawn here; the damage comes by message.
func _show_fire(r: Dictionary, q: Dictionary, i: int) -> void:
	var w: Dictionary = q.arms[i]
	var from := barrel(r, "arm_r" if i == 0 else "arm_l")
	var o: Vector3 = r.pos + Vector3(0, EYE, 0)
	var d := Vector3(-sin(r.yaw) * cos(r.pitch), sin(r.pitch), -cos(r.yaw) * cos(r.pitch))
	var far := map.ray(o, d, w.reach)
	var to := _seg(o, d, pos + Vector3(0, 2.6, 0))
	if to.x < 1.5 and to.y < far:                        # they are on me
		far = to.y
	var at := o + d * far
	d = (at - from).normalized()
	q.wait[i] = w.gap
	match str(w.kind):
		"flame":
			_ev.append({"e": "flame", "from": from, "d": d, "reach": w.reach, "own": false})
		"beam":
			_ev.append({"e": "beam", "from": from, "to": at, "arm": -1})
		"rail":
			_ev.append({"e": "lance", "r": r, "from": from, "to": at})
		_:
			for k in int(w.n):
				var dd := _spread(d, w.spread)
				if w.kind == "missile":
					dd = (d + Vector3(d.z, 0, -d.x) * (k - (w.n - 1) * 0.5) * 0.06 + Vector3(0, 0.16, 0)).normalized()
				elif w.kind == "shell":
					dd = (d + Vector3(0, 0.10 + clampf(far / 230.0, 0.0, 0.6), 0)).normalized()
				shots.append({"team": 1, "kind": "bolt" if w.kind == "slug" else w.kind, "p": from, "v": dd * w.speed, "dmg": 0.0, "blast": w.blast, "life": minf(6.0, w.reach / w.speed if w.kind != "missile" else 5.0), "lost": not r.sees, "arm": i})
			_ev.append({"e": "robot_missile" if w.kind in ["missile", "shell"] else "robot_shot", "r": r, "p": from})

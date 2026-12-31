extends RefCounted

## The Hunt: the rules of one hunt. Pure logic, no nodes: a walk through a region (sniper_hold_land.gd) with its animals
## (sniper_hold_data.gd, bodies in sniper_hold_rig.gd), what they see, smell and hear of you, the rifle, the bullet and
## what it meets inside the body, and the points. step() returns the events the game turns into sound, words and film.
##
## yaw 0 looks along -z; a yaw of +90 degrees looks along -x. An animal's own yaw turns its +x (the nose) instead.

const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const Land = preload("res://scripts/games/sniper_hold/sniper_hold_land.gd")
const Rig = preload("res://scripts/games/sniper_hold/sniper_hold_rig.gd")

const G := 9.81
const TALL := 1.62               # eye height standing / crouching
const LOW := 0.95
const WALK := 3.0
const RUN := 6.2
const CREEP := 1.35
const LUNGS := 5.0               # seconds you can hold your breath
const ZERO := {"r22": 60.0, "r243": 120.0, "r308": 120.0, "r300": 150.0, "r338": 200.0, "r416": 100.0}
const SPOT_T := 0.7              # seconds in the scope until you know what it is
const CHARGE_AT := 2.4           # metres at which a charge ends the hunt
const KEEP := 0.7                # what you keep of the hunt's points then
const NEAR := 210.0              # bodies further away than this are only moved now and then

var rng := RandomNumberGenerator.new()
var seed_used := 1
var region := 0
var land: Land
var gear := {}                   # id -> steps bought
var rifles: Array = []           # ids you own
var rifle := {}                  # the one in your hands (Data.RIFLES)
var known := {}                  # species taken before this hunt (for the new-species bonus)

var pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var crouch := false
var move := Vector2.ZERO         # x right, y forward, length 0..1
var run := false
var vel := Vector3.ZERO
var eye_h := TALL
var walked := 0.0                # metres, for steps and the bobbing of the hands
var noise := 0.0                 # 0 still .. 1.7 running
var scoped := false
var zoom := 4.0
var holding := false
var lungs := 1.0
var gasp := 0.0
var pulse := 72.0
var strain := 0.0                # out of breath from running, 0..1
var bolt := 0.0
var mag := 5
var kick := 0.0
var _beat := 0.0

var wind := Vector2.ZERO         # m/s, where it blows TO (x, z)
var _wind_to := Vector2.ZERO
var _wind_t := 0.0

var animals: Array = []
var tracks: Array = []           # {p, yaw, herd, id, age}: prints on the ground
var bullets: Array = []
var time_left := 0.0
var t := 0.0
var rounds := 0
var tags := 0
var points := 0
var shots := 0
var hits := 0
var bag: Array = []              # {id, organ, d, pts, calm, far, fresh}
var fined := 0
var over := false
var why := ""                    # "tags", "rounds", "time", "protected", "charged", "home"
var call_t := 0.0
var helped := 0.0                # seconds the Eagle Eye still shows the nearest game
var focus = null                 # the animal in the middle of the scope
var _uid := 1
var _slot := 0
var _track_t := 0.0

func begin(p_region: int, p_seed: int, p_rifles: Array, p_rifle: String, p_gear: Dictionary, p_known: Dictionary) -> void:
	region = p_region
	seed_used = p_seed
	rng.seed = p_seed
	rifles = p_rifles.duplicate()
	gear = p_gear.duplicate()
	known = p_known.duplicate()
	take_rifle(p_rifle)
	land = Land.new()
	land.make(Data.REGIONS[region].land, p_seed % 5)          # five different grounds a region
	pos = land.start
	yaw = land.start_yaw
	time_left = Data.DAY
	rounds = Data.ROUNDS
	tags = Data.TAGS
	var a := rng.randf() * TAU
	wind = Vector2.from_angle(a) * rng.randf_range(1.0, 3.6)
	_wind_to = wind
	_populate()

func take_rifle(id: String) -> void:
	rifle = Data.find(Data.RIFLES, id)
	mag = mini(int(rifle.mag), maxi(rounds, 1))
	zoom = minf(maxf(zoom, 3.0), rifle.zoom)
	bolt = 0.8

func step_of(g: String) -> float:
	return float(gear.get(g, 0)) * float(Data.find(Data.GEAR, g).add)

func eye() -> Vector3:
	return pos + Vector3(0, eye_h, 0)

static func facing(p_yaw: float, p_pitch: float) -> Vector3:
	return Vector3(-sin(p_yaw) * cos(p_pitch), sin(p_pitch), -cos(p_yaw) * cos(p_pitch))

# ------------------------------------------------ the animals

func _populate() -> void:
	var r: Dictionary = Data.REGIONS[region]
	var most: int = Data.RIFLES.filter(func(x): return x.id in rifles).reduce(func(a, x): return maxi(a, int(x.power)), 1)
	for id in r.animals:
		var a := Data.animal(id)
		var groups := 1
		if int(a.find) == 3:
			groups = 3 if int(a.size) <= most else 2
		elif int(a.find) == 2:
			groups = 2 if int(a.size) <= most else 1
		elif rng.randf() > 0.72:                       # the rare ones are not there every day
			groups = 0
		for g in groups:
			_herd(id, int(a.find))
	var safe: Array = r.safe.duplicate()
	var first: String = safe[rng.randi() % safe.size()]
	_herd(first, 1)
	if rng.randf() < 0.35:
		safe.erase(first)
		_herd(safe[rng.randi() % safe.size()], 1)

func _herd(id: String, rare: int) -> void:
	var a := Data.animal(id)
	var best := Vector3.ZERO
	var top := -INF
	for k in 90:
		var x := rng.randf_range(-Land.PLAY + 14.0, Land.PLAY - 14.0)
		var z := rng.randf_range(-Land.PLAY + 14.0, Land.PLAY - 14.0)
		var d := Vector2(x - pos.x, z - pos.z).length()
		if d < (75.0 if rare > 1 else 170.0):
			continue
		var s := land.suits(a.home, x, z) + rng.randf() * 0.35
		for o in animals:
			if o.leader and Vector2(o.pos.x - x, o.pos.z - z).length() < 46.0:
				s -= 0.7
		if s > top:
			top = s
			best = land.ground(x, z)
	var n := rng.randi_range(a.herd[0], a.herd[1])
	var herd := _uid
	for i in n:
		var p := best
		if i > 0:
			var gap: float = 2.0 + 2.2 * float(Rig.all()[id].h)
			p += Vector3(rng.randf_range(-gap, gap) * 1.6, 0, rng.randf_range(-gap, gap) * 1.6)
			p = land.slide(p, land.ground(p.x, p.z), 0.6, Land.PLAY - 4.0)
		animals.append(_animal(id, p, herd, i == 0))
	_trail(id, best, herd)

func _animal(id: String, p: Vector3, herd: int, leader: bool) -> Dictionary:
	var rig := Rig.new()
	rig.setup(id, rng.randf())
	var a := {"uid": _uid, "id": id, "herd": herd, "leader": leader, "pos": p, "yaw": rng.randf() * TAU, "state": "graze", "t": rng.randf_range(1.0, 9.0),
		"sus": 0.0, "speed": 0.0, "go": p, "rig": rig, "spotted": false, "look": 0.0, "slow": 0.0, "pitch": 0.0, "voice": rng.randf_range(6.0, 40.0), "hit": {}, "wait": 0.0}
	_uid += 1
	return a

## Where the herd came from: prints that lead to it, freshest near the herd.
func _trail(id: String, to: Vector3, herd: int) -> void:
	var h: float = Rig.all()[id].h
	var stride := clampf(h * 1.5, 0.7, 2.6)
	var a := rng.randf() * TAU
	if rng.randf() < 0.6:                              # more often than not the trail passes on your side
		a = atan2(pos.z - to.z, pos.x - to.x) + rng.randf_range(-0.7, 0.7)
	var p := to
	var len_ := rng.randf_range(90.0, 150.0)
	var s := 0.0
	var side := 1.0
	while s < len_:
		a += rng.randf_range(-0.12, 0.12)
		var q := p + Vector3(cos(a), 0, sin(a)) * stride
		if absf(q.x) > Land.PLAY or absf(q.z) > Land.PLAY or land.water_edge(q.x, q.z) < 0.5:
			a += 0.5
			s += stride
			continue
		var back := Vector2(p.x - q.x, p.z - q.z).normalized()
		var off := Vector3(-back.y, 0, back.x) * side * 0.10 * h
		side = -side
		var g := land.ground(q.x + off.x, q.z + off.z)
		tracks.append({"p": g, "yaw": atan2(-back.y, back.x), "herd": herd, "id": id, "age": s / len_})
		p = q
		s += stride

func alive(a: Dictionary) -> bool:
	return a.state != "dead" and a.state != "gone"

## An animal's body in the world now (or `ahead` seconds from now, if it keeps its way).
func placed(a: Dictionary, ahead: float = 0.0) -> Transform3D:
	var p: Vector3 = a.pos
	if ahead > 0.0 and a.speed > 0.2:
		p += Vector3(cos(a.yaw), 0, -sin(a.yaw)) * a.speed * ahead
		p.y = land.height(p.x, p.z)
	return a.rig.place(p, a.yaw, a.pitch)

func middle(a: Dictionary) -> Vector3:
	return placed(a) * a.rig.organ_at("lung_r")

func _turn(a: Dictionary, want: float, rate: float, dt: float) -> void:
	a.yaw = wrapf(a.yaw + clampf(wrapf(want - a.yaw, -PI, PI), -rate * dt, rate * dt), -PI, PI)

func _step_animal(a: Dictionary, dt: float, ev: Array) -> void:
	var d: Dictionary = Data.animal(a.id)
	var rig: Rig = a.rig
	var to_me := Vector2(pos.x - a.pos.x, pos.z - a.pos.z)
	var dist := to_me.length()
	a.t -= dt
	if a.state == "dead":
		if rig.fall < 1.0:
			rig.fall = minf(rig.fall + dt / (0.55 + 0.35 * rig.h), 1.0)
			rig.pose()
		return
	if a.state == "gone":
		return
	if a.has("falls"):                          # hit for good: it goes down after its last steps, whatever it was doing
		a.falls -= dt
		if a.falls <= 0.0:
			_drop(a, ev)
			return
	_senses(a, d, dist, to_me, dt, ev)
	var want := 0.0
	rig.want_graze = 0.0
	rig.want_alert = 0.0
	rig.want_look = 0.0
	match a.state:
		"graze":
			rig.want_graze = 1.0 if a.wait <= 0.0 else 0.0
			a.wait -= dt
			if a.wait <= -7.0 - fmod(a.uid * 1.7, 5.0):          # now and then the head comes up
				a.wait = 1.6 + fmod(a.uid * 0.7, 1.5)
			if a.t <= 0.0:
				a.state = "walk"
				a.go = _next_place(a, d)
				a.t = 24.0
		"walk":
			want = d.walk
			if _reached(a, 1.4) or a.t <= 0.0:
				a.state = "graze"
				a.t = rng.randf_range(6.0, 20.0)
		"called":
			want = d.walk * 1.25
			if _reached(a, 3.0) or a.t <= 0.0:
				a.state = "alert"
				a.t = 3.5
				a.sus = maxf(a.sus, 0.35)
		"alert":
			rig.want_alert = 1.0
			var ang := atan2(-to_me.y, to_me.x)
			rig.want_look = clampf(wrapf(a.yaw - ang, -PI, PI), -1.2, 1.2)
			if absf(wrapf(ang - a.yaw, -PI, PI)) > 1.3:
				_turn(a, ang, 0.8, dt)
			if a.sus < 0.30 and a.t <= 0.0:
				a.state = "graze"
				a.t = rng.randf_range(4.0, 12.0)
		"flee", "hurt":
			want = d.run
			if a.state == "hurt" and a.has("falls"):
				want *= clampf(0.55 + a.falls * 0.12, 0.45, 0.95)
			if _reached(a, 6.0) or a.t <= 0.0:
				if a.t > 0.0 and dist < 120.0:
					a.go = _away(a, 70.0)
				elif a.state == "flee" or not a.has("falls"):
					a.state = "alert"
					a.t = 6.0
					a.sus = 0.6
		"charge":
			want = d.run * 0.92
			a.go = pos
			if dist < CHARGE_AT + rig.long * 0.4:
				ev.append({"e": "charged", "a": a})
				_finish("charged", ev)
				return
			if a.t <= 0.0:
				a.state = "flee"
				a.go = _away(a, 90.0)
				a.t = 14.0
	if want > 0.0:
		_walk(a, d, want, dt)
	else:
		a.speed = move_toward(a.speed, 0.0, dt * 9.0)
	rig.speed = a.speed
	# its voice
	a.voice -= dt
	if a.voice <= 0.0:
		a.voice = rng.randf_range(35.0, 80.0)
		if a.leader and a.state in ["graze", "walk"] and dist < 230.0:
			ev.append({"e": "voice", "a": a, "d": dist})

func _reached(a: Dictionary, r: float) -> bool:
	return Vector2(a.go.x - a.pos.x, a.go.z - a.pos.z).length() < r

func _walk(a: Dictionary, d: Dictionary, want: float, dt: float) -> void:
	var to := Vector2(a.go.x - a.pos.x, a.go.z - a.pos.z)
	var dir := to.normalized() if to.length() > 0.1 else Vector2(cos(a.yaw), -sin(a.yaw))
	# around trunks, away from water
	for tr in land.near(a.pos.x + dir.x * 3.0, a.pos.z + dir.y * 3.0, 1.6 + a.rig.h * 0.4):
		var q := Vector2(a.pos.x - tr.p.x, a.pos.z - tr.p.z)
		var side := signf(dir.cross(-q))
		dir = (dir + Vector2(dir.y, -dir.x) * (side if side != 0.0 else 1.0) * 0.9).normalized()
	if land.height(a.pos.x + dir.x * 5.0, a.pos.z + dir.y * 5.0) < 0.0:
		dir = dir.rotated(1.1 if a.uid % 2 == 0 else -1.1)
	_turn(a, atan2(-dir.y, dir.x), 2.2 if a.speed < 4.0 else 3.4, dt)
	a.speed = move_toward(a.speed, want, dt * (2.0 if want < 3.0 else 11.0))
	var f := Vector3(cos(a.yaw), 0, -sin(a.yaw))
	var from: Vector3 = a.pos
	var next := land.slide(from, from + f * a.speed * dt, 0.35, Land.HALF - 12.0)
	if from.distance_to(next) < a.speed * dt * 0.25:       # stuck: try somewhere else
		a.slow += dt
		if a.slow > 0.8:
			a.slow = 0.0
			a.go = _away(a, 40.0) if want > 4.0 else _next_place(a, d)
	else:
		a.slow = 0.0
	a.pos = next
	var up := land.height(next.x + f.x * 1.2, next.z + f.z * 1.2) - land.height(next.x - f.x * 1.2, next.z - f.z * 1.2)
	a.pitch = lerpf(a.pitch, clampf(atan2(up, 2.4), -0.5, 0.5), 1.0 - exp(-dt * 6.0))

func _leader(a: Dictionary) -> Dictionary:
	for o in animals:
		if o.herd == a.herd and o.leader and alive(o):
			return o
	return a

func _next_place(a: Dictionary, d: Dictionary) -> Vector3:
	var l := _leader(a)
	if l != a:
		return land.ground(l.pos.x + rng.randf_range(-9, 9), l.pos.z + rng.randf_range(-9, 9))
	var best: Vector3 = a.pos
	var top := -INF
	for k in 8:
		var an := rng.randf() * TAU
		var r := rng.randf_range(12.0, 34.0)
		var x := clampf(a.pos.x + cos(an) * r, -Land.PLAY + 6.0, Land.PLAY - 6.0)
		var z := clampf(a.pos.z + sin(an) * r, -Land.PLAY + 6.0, Land.PLAY - 6.0)
		var s := land.suits(d.home, x, z) + rng.randf() * 0.4
		if s > top:
			top = s
			best = land.ground(x, z)
	return best

func _away(a: Dictionary, r: float) -> Vector3:
	var from := Vector2(a.pos.x - pos.x, a.pos.z - pos.z)
	var an := from.angle() + rng.randf_range(-0.7, 0.7)
	for k in 6:
		var x: float = a.pos.x + cos(an) * r
		var z: float = a.pos.z + sin(an) * r
		if absf(x) < Land.PLAY - 2.0 and absf(z) < Land.PLAY - 2.0 and land.water_edge(x, z) > 2.0:
			return land.ground(x, z)
		an += 0.9 * (1.0 if a.uid % 2 == 0 else -1.0)
	return land.ground(clampf(a.pos.x, -200, 200), clampf(a.pos.z, -200, 200))

## What it notices of you. "sus" goes from 0 (calm) over 0.45 (head up) to 1 (it runs, or it comes for you).
func _senses(a: Dictionary, d: Dictionary, dist: float, to_me: Vector2, dt: float, ev: Array) -> void:
	a.look -= dt
	if a.look <= 0.0:
		a.look = 0.35 + fmod(a.uid * 0.13, 0.2)
		var gain := 0.0
		var sees := sight_of(a, d)
		if dist < sees:
			var head: Vector3 = placed(a) * (a.rig.glob[5].origin)
			if land.clear(head, eye()) >= 0.999:
				gain += 0.20 + 0.85 * pow(1.0 - dist / sees, 1.4)
		var nose := smell_of(a, d, to_me)
		if dist < nose:
			gain += 0.10 + 0.55 * (1.0 - dist / nose)
		var ears := hear_of(d)
		if dist < ears:
			gain += 0.15 + 0.9 * (1.0 - dist / ears)
		a.gain = gain
	var g: float = a.get("gain", 0.0)
	a.sus = clampf(a.sus + (g if g > 0.0 else -0.07) * dt, 0.0, 1.0)
	if a.state in ["graze", "walk", "called"] and a.sus > 0.45:
		a.state = "alert"
		a.t = 4.0
		ev.append({"e": "alert", "a": a, "d": dist})
	elif a.state == "alert" and a.sus >= 1.0:
		startle(a, dist, ev)

func sight_of(a: Dictionary, d: Dictionary) -> float:
	var s: float = d.sight * (1.0 - step_of("camo"))
	s *= 0.52 if crouch else 1.0
	s *= 0.72 if vel.length() < 0.2 else (1.25 if run and vel.length() > 4.0 else 1.0)
	if land.cover(eye(), a.pos) > 0.0:
		s *= 0.6
	if a.state == "graze" and a.wait <= 0.0:
		s *= 0.62
	return s

func smell_of(_a: Dictionary, d: Dictionary, to_me: Vector2) -> float:
	# the wind has to carry you to it: from me to the animal, along the wind
	var along := (-to_me.normalized()).dot(wind.normalized())
	return d.nose * (1.0 - step_of("scent")) * smoothstep(0.55, 0.95, along) * clampf(wind.length() / 2.0, 0.3, 1.0)

func hear_of(d: Dictionary) -> float:
	return d.ear * noise * (1.0 - step_of("boots"))

func startle(a: Dictionary, dist: float, ev: Array) -> void:
	var d := Data.animal(a.id)
	if float(d.danger) > 0.2 and dist < 42.0 and rng.randf() < float(d.danger) * 0.8 and a.state != "hurt":
		a.state = "charge"
		a.t = 16.0
		ev.append({"e": "charge", "a": a, "d": dist})
		return
	for o in animals:
		if o.herd == a.herd and o.state in ["graze", "walk", "called", "alert"] and Vector2(o.pos.x - a.pos.x, o.pos.z - a.pos.z).length() < 70.0:
			o.state = "flee"
			o.sus = 1.0
			o.t = rng.randf_range(12.0, 20.0)
			o.go = _away(o, rng.randf_range(80.0, 130.0))
	ev.append({"e": "flee", "a": a, "d": dist})

func _drop(a: Dictionary, ev: Array) -> void:
	a.state = "dead"
	a.speed = 0.0
	a.rig.speed = 0.0
	a.rig.side = 1.0 if a.uid % 2 == 0 else -1.0
	ev.append({"e": "down", "a": a})

# ------------------------------------------------ you

func breath() -> float:
	return sin(t * (1.5 + strain * 2.2))

## The drift of the sights, radians (x right, y up).
func sway() -> Vector2:
	var k := 0.0042 * float(rifle.sway) * (1.0 - step_of("rest"))
	k *= 0.55 if crouch else 1.0
	k *= 1.0 + strain * 1.6 + clampf(vel.length() / 3.0, 0.0, 1.5)
	if holding and gasp <= 0.0:
		k *= 0.12
	elif gasp > 0.0:
		k *= 1.9
	var o := Vector2(sin(t * 0.83) + 0.45 * sin(t * 1.9 + 1.0), 0.75 * sin(t * 1.21 + 0.6) + breath() * 0.55) * k
	o.y += _thump() * 0.00055 * (1.0 + strain)
	return o

func _thump() -> float:
	var f := fmod(_beat, 1.0)
	return exp(-f * 14.0) + 0.55 * exp(-absf(f - 0.28) * 22.0)

func set_hold(on: bool) -> void:
	holding = on and gasp <= 0.0 and lungs > 0.02

## Along which way the rifle points right now.
func aim() -> Vector3:
	var s := sway() if scoped else Vector2.ZERO
	return facing(yaw - s.x, pitch + s.y + kick * 0.035 * float(rifle.kick))

func drop_at(d: float) -> float:
	var v: float = rifle.speed
	var tt := d / v * (1.0 + d * 0.0004)
	return 0.5 * G * tt * tt

## Radians the bullet lands under the cross at d metres (less than 0 = above).
func hold_over(d: float) -> float:
	var z: float = ZERO[rifle.id]
	return drop_at(d) / d - drop_at(z) / z

func can_fire() -> bool:
	return not over and bolt <= 0.0 and rounds > 0 and tags > 0

func fire(ev: Array) -> bool:
	if not can_fire():
		return false
	rounds -= 1
	mag -= 1
	shots += 1
	bolt = rifle.bolt
	if mag <= 0 and rounds > 0:
		bolt = 2.4
		mag = mini(int(rifle.mag), rounds)
		ev.append({"e": "reload"})
	var from := eye()
	var dir := aim()
	# the barrel sits a little up, so that it hits the cross at the distance it is sighted in for
	var z: float = ZERO[rifle.id]
	var up := dir.cross(Vector3.UP).cross(dir).normalized()
	dir = (dir + up * (drop_at(z) / z)).normalized()
	var res := trace(from, dir)
	bullets.append(res)
	kick = 1.0
	ev.append({"e": "shot", "res": res})
	# the crack of it
	for a in animals:
		if not alive(a) or a.state in ["hurt", "charge", "flee"]:
			continue
		var d := Vector2(a.pos.x - pos.x, a.pos.z - pos.z).length()
		if d < float(rifle.loud):
			a.sus = 1.0
			a.scare = d / 340.0 + 0.15
		elif d < float(rifle.loud) * 1.7:
			a.sus = maxf(a.sus, 0.5)
	return true

## The way of a bullet: {"t": seconds, "p": where it ends, "path": points, "a": animal or null, "hit": strike, "d": metres, "what": "animal" / "ground" / "wood" / "sky"}
func trace(from: Vector3, dir: Vector3) -> Dictionary:
	var p := from
	var v: Vector3 = dir * float(rifle.speed)
	var tt := 0.0
	var path: Array = [from]
	var push := Vector3(wind.x, 0, wind.y)
	while tt < 1.6 and p.distance_to(from) < 700.0:
		var dt := 0.012
		var q := p + v * dt + Vector3(0, -0.5 * G * dt * dt, 0)
		var part := 1.0
		var got = null
		var strike := {}
		for a in animals:
			if not alive(a):
				continue
			var c: Vector3 = a.pos + Vector3(0, a.rig.h * 0.7, 0)
			var near := Geometry3D.get_closest_point_to_segment(c, p, q)
			if near.distance_to(c) > a.rig.long + 2.5:
				continue
			a.rig.pose()
			var inv := placed(a, tt).affine_inverse()
			var s: Dictionary = a.rig.strike(inv * p, inv.basis * (q - p), Data.ORGANS.keys())
			if not s.is_empty() and s.t < part:
				part = s.t
				got = a
				strike = s
				strike["from"] = inv * p
				strike["way"] = (inv.basis * (q - p)).normalized()
				strike["enter"] = inv * (p + (q - p) * s.t)
		var block := land.clear(p, q)
		if block < part and block < 0.999:
			p += (q - p) * block
			path.append(p)
			return {"t": tt + dt * block, "p": p, "path": path, "a": null, "hit": {}, "d": p.distance_to(from), "what": "ground" if p.y < land.height(p.x, p.z) + 0.15 else "wood"}
		if got != null:
			p += (q - p) * part
			path.append(p)
			return {"t": tt + dt * part, "p": p, "path": path, "a": got, "hit": strike, "d": p.distance_to(from), "what": "animal"}
		p = q
		path.append(p)
		v += Vector3(0, -G * dt, 0) + push * dt * 0.9
		v *= 1.0 - 0.00045 * v.length() * dt
		tt += dt
		if absf(p.x) > Land.HALF or absf(p.z) > Land.HALF:
			break
	return {"t": tt, "p": p, "path": path, "a": null, "hit": {}, "d": p.distance_to(from), "what": "sky"}

## Too small a rifle: one size under it only the heart and the brain count, two sizes under nothing does.
static func reaches(power: int, size: int, organ: String) -> bool:
	if organ == "muscle":
		return false
	if power >= size:
		return true
	return power == size - 1 and organ in ["heart", "brain"]

func _land_hit(b: Dictionary, ev: Array) -> void:
	var a: Dictionary = b.a
	if not alive(a):
		return
	var d := Data.animal(a.id)
	var organ: String = b.hit.organ
	var o: Dictionary = Data.ORGANS[organ]
	var calm: bool = a.state in ["graze", "walk", "called"] or (a.state == "alert" and a.sus < 1.0)
	if a.has("falls"):                          # it was already going down
		return
	hits += 1
	var good := reaches(int(rifle.power), int(d.size), organ)
	var card := {"id": a.id, "organ": organ, "d": b.d, "calm": calm, "fresh": false, "pts": 0, "small": false, "big": false, "legal": Data.legal(a.id), "organs": b.hit.organs, "far": 0.0}
	a.hit = b.hit
	a.sus = 1.0
	if not good:
		card.small = organ != "muscle"
		a.state = "flee"
		a.t = 25.0
		a.go = _away(a, 140.0)
		if float(d.danger) >= 0.3 and b.d < 90.0:
			a.state = "charge"
			a.t = 18.0
		ev.append({"e": "hit", "a": a, "b": b, "card": card, "kill": false})
		return
	if not card.legal:
		fined += Data.FINE
		points -= Data.FINE
		card.pts = -Data.FINE
	else:
		card.fresh = not known.has(a.id)
		known[a.id] = true
		card.big = int(rifle.power) - int(d.size) >= 2
		card.far = clampf((b.d - 80.0) / 400.0, 0.0, 0.5)
		var k: float = o.mult * (1.0 + card.far + (Data.CALM_BONUS if calm else 0.0) + (Data.NEW_BONUS if card.fresh else 0.0))
		if card.big:
			k *= 0.5
		card.pts = maxi(int(round(d.pts * k / 5.0)) * 5, 5)
		points += card.pts
		tags -= 1
		bag.append(card)
	var secs: float = o.run
	if secs <= 0.0:
		_drop(a, ev)
	else:
		a.falls = secs
		a.state = "hurt" if a.state != "charge" else "charge"
		a.t = secs + 5.0
		if a.state == "hurt":
			a.go = _away(a, 90.0)
	ev.append({"e": "hit", "a": a, "b": b, "card": card, "kill": true})

## The hunter's own call: game nearby that is still calm comes to have a look. Returns how many heard it (-1: not yet).
func call_out() -> int:
	if call_t > 0.0 or int(gear.get("calls", 0)) <= 0:
		return -1
	call_t = 18.0
	var n := 0
	for a in animals:
		if a.state in ["graze", "walk"] and Data.legal(a.id):
			var d := Vector2(a.pos.x - pos.x, a.pos.z - pos.z).length()
			if d < 80.0 + 50.0 * int(gear.calls) and rng.randf() < 0.25 + step_of("calls"):
				a.state = "called"
				a.t = 30.0
				var k := clampf(1.0 - 38.0 / maxf(d, 40.0), 0.0, 0.8)
				a.go = land.ground(lerpf(a.pos.x, pos.x, k), lerpf(a.pos.z, pos.z, k))
				n += 1
	return n

func nearest_game() -> Dictionary:
	var best := {}
	var top := INF
	for a in animals:
		if alive(a) and Data.legal(a.id) and not a.has("falls") and int(Data.animal(a.id).size) <= best_power():
			var d := Vector2(a.pos.x - pos.x, a.pos.z - pos.z).length()
			if d < top:
				top = d
				best = a
	return best

func best_power() -> int:
	var p := 1
	for r in Data.RIFLES:
		if r.id in rifles:
			p = maxi(p, r.power)
	return p

## Prints on the ground close enough to see: {} or {id, yaw, age, herd, d}.
func track_here() -> Dictionary:
	var see := 7.0 * (1.0 + step_of("tracker"))
	var best := {}
	var top := see
	for k in tracks:
		var d := Vector2(k.p.x - pos.x, k.p.z - pos.z).length()
		if d < top:
			top = d
			best = {"id": k.id, "yaw": k.yaw, "age": k.age, "herd": k.herd, "d": d}
	return best

func look(dx: float, dy: float) -> void:
	yaw = wrapf(yaw - dx, -PI, PI)
	pitch = clampf(pitch - dy, -1.2, 1.2)

func step(dt: float) -> Array:
	var ev: Array = []
	if over:
		return ev
	t += dt
	time_left -= dt
	call_t = maxf(call_t - dt, 0.0)
	helped = maxf(helped - dt, 0.0)
	# breath and heart
	if holding:
		lungs -= dt / LUNGS
		if lungs <= 0.0:
			lungs = 0.0
			holding = false
			gasp = 2.2
			ev.append({"e": "gasp"})
	else:
		lungs = minf(lungs + dt / 4.0, 1.0)
	gasp = maxf(gasp - dt, 0.0)
	strain = clampf(strain + (0.16 if vel.length() > 4.0 else -0.12) * dt, 0.0, 1.0)
	pulse = lerpf(pulse, 68.0 + strain * 62.0 + (14.0 if scoped else 0.0), 1.0 - exp(-dt * 0.8))
	var b0 := int(_beat)
	_beat += pulse / 60.0 * dt
	if int(_beat) != b0:
		ev.append({"e": "beat"})
	kick = move_toward(kick, 0.0, dt * 3.2)
	bolt = maxf(bolt - dt, 0.0)
	# the wind turns slowly
	_wind_t -= dt
	if _wind_t <= 0.0:
		_wind_t = rng.randf_range(25.0, 50.0)
		_wind_to = wind.rotated(rng.randf_range(-0.7, 0.7)).normalized() * rng.randf_range(0.8, 4.0)
	wind = wind.lerp(_wind_to, 1.0 - exp(-dt * 0.12))
	# walking
	var top := CREEP if crouch else (RUN if run and not scoped else WALK)
	if scoped:
		top *= 0.45
	var m := move.limit_length(1.0)
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var go := (f * m.y + r * m.x) * top
	go *= clampf(1.0 - land.steep(pos.x, pos.z) * 1.4, 0.45, 1.0)
	if land.height(pos.x, pos.z) < -0.05:
		go *= 0.55
	vel = vel.lerp(go, 1.0 - exp(-dt * 9.0))
	var was := pos
	if vel.length() > 0.02:
		pos = land.slide(pos, pos + vel * dt, 0.38)
	pos.y = land.height(pos.x, pos.z)
	var w0 := walked
	walked += Vector2(pos.x - was.x, pos.z - was.z).length()
	var stride := 1.5 if run and not crouch else 0.85
	if int(walked / stride) != int(w0 / stride):
		ev.append({"e": "step", "water": pos.y < 0.0})
	var sp := vel.length()
	noise = lerpf(noise, 0.0 if sp < 0.2 else (0.22 if crouch else (1.65 if sp > 4.0 else 0.72)), 1.0 - exp(-dt * 5.0))
	eye_h = lerpf(eye_h, LOW if crouch else TALL, 1.0 - exp(-dt * 8.0))
	# the animals: those far off think in turns (four times slower, with four times the time)
	for i in animals.size():
		var a: Dictionary = animals[i]
		if a.state == "gone" or (a.state == "dead" and a.rig.fall >= 1.0):
			continue
		a.owed = a.get("owed", 0.0) + dt
		var close: bool = absf(a.pos.x - pos.x) + absf(a.pos.z - pos.z) < 95.0 or a.state in ["charge", "hurt", "dead"] or (focus != null and a.uid == focus.uid)
		if not close and (i + _slot) % 4 != 0:
			continue
		var due: float = a.owed
		a.owed = 0.0
		if a.has("scare"):
			a.scare -= due
			if a.scare <= 0.0:
				a.erase("scare")
				if a.state in ["graze", "walk", "called", "alert"]:
					startle(a, Vector2(a.pos.x - pos.x, a.pos.z - pos.z).length(), ev)
		_step_animal(a, due, ev)
		if over:
			return ev
		if a.state != "dead":
			a.rig.tick(due)
	_slot += 1
	# bullets on their way
	for b in bullets.duplicate():
		b.t -= dt
		if b.t <= 0.0:
			bullets.erase(b)
			if b.a != null:
				_land_hit(b, ev)
			else:
				ev.append({"e": "miss", "p": b.p, "what": b.what, "d": b.d})
	_spot(dt, ev)
	if not over:
		_ends(ev)
	return ev

## What the scope rests on: after a moment you know what it is.
func _spot(dt: float, ev: Array) -> void:
	focus = null
	if not scoped:
		return
	var from := eye()
	var dir := facing(yaw, pitch)
	var top := 0.9
	for a in animals:
		if not alive(a):
			continue
		var c := middle(a)
		var to := c - from
		var d := to.length()
		var ang := acos(clampf(to.normalized().dot(dir), -1.0, 1.0))
		var size: float = a.rig.long * 0.75 / d
		if ang < size + 0.012 and ang / (size + 0.012) < top and land.clear(from, c) >= 0.99:
			top = ang / (size + 0.012)
			focus = a
	if focus != null:
		focus.seen = focus.get("seen", 0.0) + dt
		if focus.seen > SPOT_T and not focus.spotted:
			focus.spotted = true
			ev.append({"e": "spot", "a": focus})

func _ends(ev: Array) -> void:
	for a in animals:
		if a.has("falls") and alive(a):
			return                                   # let it fall first
	if not bullets.is_empty():
		return
	if fined > 0:
		_finish("protected", ev)
	elif tags <= 0:
		_finish("tags", ev)
	elif rounds <= 0:
		_finish("rounds", ev)
	elif time_left <= 0.0:
		_finish("time", ev)

func go_home(ev: Array) -> void:
	_finish("home", ev)

func _finish(reason: String, ev: Array) -> void:
	if over:
		return
	over = true
	why = reason
	if reason == "charged":
		points = int(points * KEEP) if points > 0 else points
	ev.append({"e": "over", "why": reason})

# ------------------------------------------------ save

func to_dict() -> Dictionary:
	var list: Array = []
	for a in animals:
		if a.state == "gone":
			continue
		list.append([a.id, a.herd, a.leader, snappedf(a.pos.x, 0.01), snappedf(a.pos.z, 0.01), snappedf(a.yaw, 0.001), a.state if a.state in ["dead", "graze"] else "graze", a.spotted, a.uid])
	return {"v": 2, "region": region, "seed": seed_used, "rifles": rifles, "rifle": rifle.id, "gear": gear, "known": known, "x": pos.x, "z": pos.z, "yaw": yaw, "pitch": pitch,
		"crouch": crouch, "wx": wind.x, "wz": wind.y, "time": time_left, "t": t, "rounds": rounds, "mag": mag, "tags": tags, "points": points, "shots": shots, "hits": hits,
		"bag": bag, "animals": list}

func from_dict(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 2 or int(d.get("region", -1)) < 0 or int(d.region) >= Data.REGIONS.size():
		return false
	begin(int(d.region), int(d.seed), d.rifles, d.rifle, d.gear, d.known)
	animals.clear()
	for l in d.animals:
		if not Data.ANIMALS.has(l[0]):
			continue
		var a := _animal(l[0], land.ground(l[3], l[4]), int(l[1]), l[2])
		a.uid = int(l[8])
		a.yaw = l[5]
		a.state = l[6]
		a.spotted = l[7]
		if a.state == "dead":
			a.rig.side = 1.0 if a.uid % 2 == 0 else -1.0
			a.rig.fall = 1.0
			a.rig.pose()
		animals.append(a)
	pos = land.ground(d.x, d.z)
	yaw = d.yaw
	pitch = d.pitch
	crouch = d.crouch
	wind = Vector2(d.wx, d.wz)
	time_left = d.time
	t = d.t
	rounds = int(d.rounds)
	mag = int(d.mag)
	tags = int(d.tags)
	points = int(d.points)
	shots = int(d.shots)
	hits = int(d.hits)
	bag = d.bag
	return true

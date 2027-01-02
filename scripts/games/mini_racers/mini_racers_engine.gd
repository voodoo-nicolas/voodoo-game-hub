extends RefCounted

## Mini Racers: the race, as pure logic (no Nodes; tools/test_mini_racers.gd races it headless). Grown out of Road Rage's
## engine: driving, drifting, places and the online part are the same; new here: ramps, holes and real flight (_lie),
## loops (_ride_loop), what the road lies on (Tracks.SURF), spills and slime, and the animals (mini_racers_beasts.gd).
## Cars live on the course's x-z plane; their height is their own (y, vy). Each step: inputs (people or the computer
## drivers) -> driving (grip, drifting, boosts) -> the ground -> the road (shoulder, bumpers, falls, pads, sticky
## patches) -> cars and animals meeting -> the cat that gives chase (Knockout, Cat Chase) -> places.
## It is a race and not a battle (owner 2026-12-31): there is nothing to pick up, throw or drop; only the house itself
## (animals, rolling things, holes) gets in your way.
## Things the screen should show or play go into `events` as [name, car id, extra]; the game empties the list every frame.

const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Beasts = preload("res://scripts/games/mini_racers/mini_racers_beasts.gd")

# ---- driving ----
const SPEEDS := [25.0, 29.0, 33.0]      # top speed (m/s) by class: Easy, Normal, Hard
const AI_SKILL := [0.88, 0.95, 1.0]     # the computer's top speed against yours
const ACCEL := 13.0
const BRAKE := 30.0
const TURN := 2.1                        # rad/s at full lock
const DRIFT_BASE := 1.15                 # rad/s while drifting, steering centred
const DRIFT_RANGE := 0.75                # steering into / out of the drift adds / takes this
const GRIP := 12.0                       # how fast sideways sliding dies (times the track's grip)
const DRIFT_GRIP := 4.0
const DRIFT_LEVELS := [1.0, 2.2, 3.6]    # seconds of charge for a blue / orange / purple mini-turbo
const TURBO_TIME := [0.6, 1.1, 1.8]
const KART_R := 1.25
const COUNT_FROM := -3.6                 # seconds before GO the race clock starts at
const GP_POINTS := [10, 7, 5, 3, 2, 1]
const NAMES := ["Pip", "Dot", "Moss", "Juno", "Tuck", "Fern"]
const GRAV := 24.0
const LOW := 2.6                         # units off the ground from which nothing on the floor touches a car
const PAD_W := 1.9                       # a boost pad: half as wide as it is drawn, and a wheel (owner 2027-01-01: "too big" at 2.6)
const PAD_L := 2.7                       # samples it is long
const CLIMB := 0.42                      # how much of a slope the top speed feels, up as well as down
const NET_LAG := 0.08                    # online: seconds a message is assumed to take

# ---- the cat that gives chase ----
const CAT_START := 22.0                  # units behind the last car when the lights go out
const CAT_WAIT := 1.8                    # seconds it crouches after GO
const CAT_PACE := [0.93, 1.04, 1.12]     # its running speed by class, as a share of a top speed (the rivals average 1.1 with their boosts)
const CAT_EATS := [3, 4, 4]              # how many it means to have eaten by the end (owner 2027-01-01: "only ate 1 player, not very scary")
const CAT_HUNGER := 0.11                 # how much quicker it runs for each one it is behind with, and slower for each one ahead
const CAT_FAR := 42.0                    # Cat Chase: farther behind than this it sprints
const CAT_NEAR := 19.0                   # Knockout: it stays this close behind the last car until the next checkpoint
const CAT_STRIDE := 23.0                 # units in one bound of its gallop (the picture and the thumps keep to it)
const CAT_BITE := 9.0                    # units from its front paws to a car it has caught
const CAT_LEAP := 0.42                   # seconds in the air
const CAT_MEAL := 2.1                    # and how long it chews
const CAT_SHOW := 2.3                    # the race is over: seconds left to see who was eaten

class Kart:
	var id := 0
	var human := false
	var pos := Vector2.ZERO
	var y := 0.0
	var a := 0.0            # heading: forward = (cos a, sin a) in x-z; growing a turns right
	var vel := Vector2.ZERO
	var f := 0.0            # forward speed (read by the screen)
	var idx := 0            # nearest track sample
	var d := 0.0            # metres right of the centre line
	var prog := 0.0         # samples travelled since the start line (negative on the grid)
	var along := 0.0        # fraction of a sample past idx (places only)
	var place := 1
	var finished := false
	var finish_time := 0.0
	var top := 30.0
	var speed_mul := 1.0
	# inputs
	var in_steer := 0.0
	var in_gas := false
	var in_brake := false
	var in_drift := false
	var gas_since := 999.0  # race clock when the throttle went down
	var rev := 0.12         # the needle: 0 idle, REV_YELLOW..REV_RED the good stretch, 1 the limiter
	var cooked := false     # went into the red before GO: the engine coughs at the start
	var stall_t := 0.0      # the engine coughs: no drive
	var check := 0          # checkpoints passed so far
	# states (seconds left)
	var boost_t := 0.0
	var boost_k := 0.3
	var drift := 0
	var charge := 0.0
	var hop_t := 0.0
	var draft_t := 0.0
	var drafting := false
	var draft_of := -1     # the kart whose air it sits in (the lines between the two)
	var spin_t := 0.0
	var flip_t := 0.0
	var fall_t := 0.0
	var safe_t := 0.0
	var vy := 0.0           # climbing (+) or dropping
	var air := 0.0          # seconds off the ground so far (0 = on it)
	var leapt := false      # this flight has been told ("jump")
	var loop_s := -1.0      # in a loop: where, in samples of the course
	var slip_t := 0.0       # on slime, soap or in a puddle: no grip
	var shake := 0.0        # how rough the ground is under it, 0..1 (read by the camera, the sounds, the dust)
	var beast_t := 0.0      # an animal just touched it: not again at once
	var offroad := false
	var mud := false
	var wrong_t := 0.0
	# computer driver
	var lane := 0.0
	var lane_t := 0.0
	var skill := 1.0
	var wait := false      # something too big to go round is on the road ahead
	# online: a kart another phone drives (see "online" below)
	var remote := false
	var gone := false       # its phone stopped sending
	var out := false       # eaten by the cat: last at a checkpoint (Knockout), or caught (Cat Chase)
	var w := 0.0            # turn rate now (rad/s), sent along so others can predict the bend
	var n_pos := Vector2.ZERO
	var n_vel := Vector2.ZERO
	var n_a := 0.0
	var n_w := 0.0
	var n_age := 0.0

	func turbo_level() -> int:
		var lv := 0
		for i in DRIFT_LEVELS.size():
			if charge >= DRIFT_LEVELS[i]:
				lv = i + 1
		return lv

## The cat that runs behind the field. Where it is: `s` samples from the start line, `d` units right of the middle.
class Hunter:
	var on := false
	var s := 0.0
	var d := 0.0
	var f := 0.0            # units/s along the road
	var mode := "wait"      # wait (crouched behind the grid), run, leap, eat, sit (nobody left to chase)
	var u := 0.0            # seconds in this mode
	var prey := -1          # who it leaps at, or has just eaten
	var s0 := 0.0           # where the leap began
	var d0 := 0.0
	var gap := 99.0         # units to the last car still running (read by the screen)
	var after := -1         # that car

var track: Dictionary = {}
var karts: Array = []
var hunter := Hunter.new()
var cat_k := 1.0           # how fast the cat runs (opts "cat"; tests)
var events: Array = []
var t := COUNT_FROM        # race clock; 0 = GO
var laps := 3
var speed_class := 1
var time_trial := false
var done := false
var finish_count := 0
var rng := RandomNumberGenerator.new()
var _near := PackedByteArray()   # per sample: what is close (see _drive)
var _tick := 0
var net := false           # an online race: some karts are `remote`
var net_out: Array = []    # [event, payload] for the other phones; the game sends and empties it
## "race", "ko" (Knockout: at each checkpoint the cat eats the last car), "cat" (Cat Chase: one way from the start to the
## mouse hole, and the cat eats whoever it catches) or "coins" (Coin Rush: alone, grab coins until the clock runs out).
var rule := "race"
var beasts: Array = []     # the animals and rolling things (Beasts.setup)
var ko_next := 0           # Knockout: checkpoints done
var show_t := 0.0          # somebody has just been eaten: the race does not end before you have seen it
var coins: Array = []      # Coin Rush: {pos (Vector3), i (sample), v (worth), got}
var coins_got := 0
var time_left := 0.0       # Coin Rush
const COIN_SECS := 45.0    # (until 2026-12-26 every Coin Rush; now: one lap, see coin_secs())
## The rev counter on the grid (owner 2026-12-26): into the red before GO = a coughing start, in the yellow at GO = a
## rocket start, the closer to its middle the longer.
const REV_YELLOW := 0.62
const REV_RED := 0.84
const REV_UP := 0.85       # per second with the throttle down
const REV_DOWN := 0.75
var _coin_at := {}         # main sample -> [index into coins]
var _own_finish := -1.0    # race clock when the kart driven on this phone crossed the line

# ---------- setup ----------

## opts: "mirror", "rule", "top" (units/s) and "skill" (a campaign cup sets its own), "tame" (no animals: tests).
## humans: how many karts people drive (0 = a demo race, 1, 2). solo = Time Trial (no rivals).
func setup(track_index: int, humans: int, p_speed_class: int, solo: bool = false, karts_n: int = 6, seed_: int = -1, opts: Dictionary = {}) -> void:
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	track = Tracks.build(track_index, bool(opts.get("mirror", false)))
	laps = int(opts.get("laps", track.laps))
	speed_class = clampi(p_speed_class, 0, 2)
	time_trial = solo
	rule = str(opts.get("rule", "race"))
	if bool(track.open):
		laps = 1
	if rule == "cat" and not Tracks.is_chase(track_index):
		rule = "race"
	# with a cat behind the field no second one sits beside the road
	beasts = [] if bool(opts.get("tame", false)) else Beasts.setup(track, track.beasts.filter(func(q): return not hunted() or str(q[0]) != "cat"))
	ko_next = 0
	show_t = 0.0
	coins.clear()
	_coin_at.clear()
	coins_got = 0
	if rule == "coins":
		laps = 1            # one lap, and a clock that lets you look for coins but not stroll (owner 2026-12-26)
	time_left = coin_secs(float(opts.get("top", SPEEDS[speed_class])))
	check_first.clear()
	t = COUNT_FROM
	done = false
	finish_count = 0
	events.clear()
	net = false
	net_out.clear()
	ko_log.clear()
	ko_judge = true
	_own_finish = -1.0
	_ko_seen = -1.0
	word = []
	karts.clear()
	_near = PackedByteArray()
	_near.resize(track.n)
	for z in track.mud:
		var zp := Tracks.at(track, z.i, z.d)
		z["pos"] = Vector2(zp.x, zp.z)
		_mark(int(z.i), 5, 1)
	for b in track.boosts:
		_mark(int(b.i) + 1, 3, 2)
	var n := 1 if solo else karts_n
	# people start at the back of the grid (the fun is in the overtaking)
	for i in n:
		var k := Kart.new()
		k.id = i
		k.human = i < humans
		var slot := (n - 1 - i) if i < humans else (i - humans)
		var back := 4.0 + slot * 2.5          # samples behind the line
		var side := (-0.22 if slot % 2 == 0 else 0.22) * float(track.width)
		var p := Tracks.at(track, -back, side)
		k.pos = Vector2(p.x, p.z)
		k.y = p.y
		k.idx = posmod(int(round(-back)), track.n)
		k.prog = -back
		var dir: Vector2 = track.dir[k.idx]
		k.a = dir.angle()
		k.d = side
		k.top = float(opts.get("top", SPEEDS[speed_class]))
		k.skill = 1.0 if k.human else float(opts.get("skill", AI_SKILL[speed_class])) * (1.0 - 0.012 * (i - humans))
		k.lane = side
		karts.append(k)
	if rule == "coins":
		_lay_coins()
	hunter = Hunter.new()
	hunter.on = hunted()
	cat_k = float(opts.get("cat", 1.0))
	hunter.s = -(4.0 + (n - 1) * 2.5) - CAT_START / float(track.step)
	_rank()

## Does the cat run behind the field?
func hunted() -> bool:
	return rule in ["ko", "cat"]

## The whole race in samples: so many laps, or from the start to the mouse hole.
func race_len() -> float:
	return float(track.finish) if bool(track.open) else float(laps * int(track.n))

## Coin Rush: the time a careful lap takes, and a little more.
func coin_secs(top: float) -> float:
	return clampf(ceilf(float(track.finish) * float(track.step) / (top * 0.72)), 30.0, 120.0)

func _mark(i: int, spread: int, bit: int) -> void:
	for j in range(-spread, spread + 1):
		var at := posmod(i + j, track.n)
		_near[at] = _near[at] | bit

func kart(i: int) -> Kart:
	return karts[i]

func racing() -> bool:
	return t >= 0.0 and not done

# ---------- one step ----------

func step(dt: float) -> void:
	var before := t
	t += dt
	if t < 0.0:
		for k in karts:
			_track_throttle(k, before)
			if not k.remote:
				_rev_up(k, dt)
		for sec in [-3, -2, -1]:
			if before < sec and t >= sec:
				events.append(["count", -1, -sec])
		return
	if before < 0.0:
		events.append(["go", -1, 0])
		for k in karts:
			_track_throttle(k, before)
			if not k.remote:
				_rev_up(k, dt)
				_launch(k)
	for k in karts:
		if k.out:
			continue
		if k.remote:
			_ghost(k, dt)
			if not k.finished:
				_checkpoints(k)
			continue
		if not k.human or k.finished:
			_think(k, dt)
		_drive(k, dt)
	if rule == "coins":
		_grab_coins(karts[0])
		time_left = maxf(0.0, time_left - dt)
		if time_left <= 0.0 and not done:
			karts[0].finished = true
			karts[0].finish_time = t
			_end_race()
			return
	_beasts_meet()
	_karts_meet()
	_drafts(dt)
	_tick += 1
	if _tick % 4 == 0:
		_rank()
	show_t = maxf(0.0, show_t - dt)
	if rule == "ko" and not done:
		_knockout()
	if hunter.on:
		_hunt(dt)
	if done or show_t > 0.0:
		return
	if rule == "ko" and ko_alive() < 2:
		_end_race()
	elif net:
		# online: over when every person still here is in, or 25 s after this phone's own kart
		var all_in := true
		for k in karts:
			if k.human and not k.finished and not k.gone and not (k.out and rule == "cat"):
				all_in = false
		# (a Knockout ends with the judge's last verdict)
		if (all_in and rule != "ko") or (_own_finish >= 0.0 and t > _own_finish + 25.0):
			_end_race()
	else:
		var all_in := true
		for k in karts:
			if k.human and not k.finished and not k.out:
				all_in = false
		if finish_count + karts.size() - ko_alive() >= karts.size() or (all_in and _humans() > 0):
			_end_race()

func _humans() -> int:
	var c := 0
	for k in karts:
		if k.human:
			c += 1
	return c

func _track_throttle(k: Kart, now: float) -> void:
	if k.in_gas:
		if k.gas_since > 900.0:
			k.gas_since = now
	else:
		k.gas_since = 999.0

## The needle on the grid: the throttle lifts it, letting go lets it sink.
func _rev_up(k: Kart, dt: float) -> void:
	if not k.human:
		return
	k.rev = clampf(k.rev + dt * (REV_UP if k.in_gas else -REV_DOWN), 0.12, 1.0)
	if k.rev > REV_RED and not k.cooked:
		k.cooked = true
		events.append(["redline", k.id, 0])

## GO: the needle in the yellow = a rocket start; once in the red = the engine coughs. In the green: an even start.
## (Before 2026-12-26: throttle pressed in the last beat = a rocket start, held since the lights = wheelspin.)
func _launch(k: Kart) -> void:
	if k.human:
		if k.cooked:
			k.stall_t = 1.3
			events.append(["burnout", k.id, 0])
		elif k.rev >= REV_YELLOW:
			var mid := (REV_YELLOW + REV_RED) / 2.0
			var close := 1.0 - absf(k.rev - mid) / (REV_RED - mid)    # 1 in the middle of the yellow, 0 at its ends
			_boost(k, 1.2 + 0.7 * close, 0.4)
			events.append(["rocket", k.id, 2 if close > 0.6 else 1])
	elif rng.randf() < 0.15 + 0.2 * speed_class:
		_boost(k, 1.5, 0.4)

## Where the needle stands while driving: up through five gears (the sounds have their own, livelier one).
const GEARS := [0.0, 0.2, 0.38, 0.57, 0.77, 1.02]
func _needle(k: Kart, dt: float) -> void:
	var ratio := absf(k.f) / maxf(k.top, 1.0)
	var g := gear_of(k) - 1
	var u := (ratio - float(GEARS[g])) / (float(GEARS[g + 1]) - float(GEARS[g]))
	var want := clampf(lerpf(0.16 if g == 0 else 0.45, 0.8, u), 0.1, 1.0)
	if k.boost_t > 0.0 or k.spin_t > 0.0:
		want = maxf(want, 0.93)
	k.rev = lerpf(k.rev, want, 1.0 - exp(-10.0 * dt))

func gear_of(k: Kart) -> int:
	var ratio := absf(k.f) / maxf(k.top, 1.0)
	var g := 0
	while g < GEARS.size() - 2 and ratio > float(GEARS[g + 1]):
		g += 1
	return g + 1

# ---------- checkpoints ----------

## Sample of checkpoint c of a lap (they stand at even distances; the last of each lap is the finish line itself).
func check_at(c: int) -> int:
	return int(track.checks[c])

## Race clock of the first kart through each checkpoint, in driving order.
var check_first := {}

## Where the i-th checkpoint of the race stands, in samples from the start.
func _check_goal(i: int) -> float:
	var per: int = track.checks.size() + 1
	if bool(track.open) and i % per == per - 1:
		return float(track.finish)
	return float(i / per * int(track.n) + (check_at(i % per) if i % per < per - 1 else int(track.n)))

func _checkpoints(k: Kart) -> void:
	var per: int = track.checks.size() + 1
	var c := k.check % per
	if k.prog + k.along < _check_goal(k.check):
		return
	var gap := 0.0
	if check_first.has(k.check):
		gap = t - float(check_first[k.check])
	else:
		check_first[k.check] = t
	if c < per - 1 and rule != "ko":      # the finish line has its own words, and so has a Knockout gate
		events.append(["check", k.id, [c, gap]])
	k.check += 1

func _boost(k: Kart, secs: float, strength: float) -> void:
	k.boost_t = maxf(k.boost_t, secs)
	k.boost_k = strength

# ---------- driving ----------

func _drive(k: Kart, dt: float) -> void:
	k.stall_t = maxf(0.0, k.stall_t - dt)
	k.slip_t = maxf(0.0, k.slip_t - dt)
	k.hop_t = maxf(0.0, k.hop_t - dt)
	k.spin_t = maxf(0.0, k.spin_t - dt)
	k.flip_t = maxf(0.0, k.flip_t - dt)
	k.safe_t = maxf(0.0, k.safe_t - dt)
	k.beast_t = maxf(0.0, k.beast_t - dt)
	k.boost_t = maxf(0.0, k.boost_t - dt)
	if k.fall_t > 0.0:
		k.fall_t -= dt
		if k.fall_t <= 0.0:
			_respawn(k)
		return
	if k.loop_s >= 0.0:
		_ride_loop(k, dt)
		return
	var n: int = track.n
	var lies: Dictionary = Tracks.SURF[track.surfs[track.surf[k.idx]]]      # what the road lies on here
	var grip: float = float(lies.grip) * (0.14 if k.slip_t > 0.0 else 1.0)
	var steer := clampf(k.in_steer, -1.0, 1.0)
	var gas := k.in_gas and k.stall_t <= 0.0
	var brake := k.in_brake
	var control := k.spin_t <= 0.0 and k.flip_t <= 0.0
	var maxv := k.top * k.speed_mul * k.skill
	var climb := slope(k.idx)
	var top := maxv * clampf(1.0 - CLIMB * climb, 0.84, 1.2) * lerpf(float(lies.top), 1.0, 0.35 if k.boost_t > 0.0 else 0.0)
	if k.boost_t > 0.0:
		top *= 1.0 + k.boost_k
	else:
		if k.offroad:
			top *= 0.5
		elif k.mud:
			top *= 0.6
	if k.drafting:
		top *= 1.04
	# drifting: starts with a hop while turning at speed; let go to fire the mini-turbo
	var flying := k.air > 0.12
	if control and not flying:
		if k.drift == 0 and k.in_drift and absf(steer) > 0.3 and k.f > maxv * 0.5 and not k.offroad:
			k.drift = 1 if steer > 0.0 else -1
			k.charge = 0.0
			k.hop_t = 0.22
			events.append(["hop", k.id, 0])
		elif k.drift != 0:
			if not k.in_drift or k.f < maxv * 0.35 or k.offroad:
				var lv := k.turbo_level()
				if lv > 0 and k.in_drift == false and not k.offroad:
					_boost(k, TURBO_TIME[lv - 1], 0.3)
					events.append(["turbo", k.id, lv])
				k.drift = 0
				k.charge = 0.0
			else:
				var was := k.turbo_level()
				k.charge += dt * (1.0 + 0.6 * steer * k.drift)
				if k.turbo_level() > was:
					events.append(["charge", k.id, k.turbo_level()])
	else:
		k.drift = 0
		k.charge = 0.0
	# turn
	var fwd := Vector2(cos(k.a), sin(k.a))
	var f0 := k.vel.dot(fwd)
	var rate := 0.0
	if control:
		if k.drift != 0:
			rate = k.drift * (DRIFT_BASE + DRIFT_RANGE * steer * k.drift)
		else:
			var bite := clampf(absf(f0) / (maxv * 0.3), 0.0, 1.0)
			rate = steer * TURN * bite * (1.0 - 0.25 * clampf(absf(f0) / maxf(top, 1.0), 0.0, 1.0))
			if f0 < -0.5:
				rate = -rate
		rate *= float(lies.turn)
		if k.slip_t > 0.0:       # the wheel does little, the car swims
			rate = rate * 0.45 + 1.5 * sin(t * 7.0 + k.id * 2.0) * clampf(k.slip_t * 2.0, 0.0, 1.0)
		if flying:
			rate *= 0.3          # in the air the wheel does little
	k.w = rate
	k.a = wrapf(k.a + rate * dt, -PI, PI)
	fwd = Vector2(cos(k.a), sin(k.a))
	var side := Vector2(-fwd.y, fwd.x)
	var f := k.vel.dot(fwd)
	var l := k.vel.dot(side)
	if flying:
		pass
	elif control:
		if gas:
			if f < top:
				f = minf(top, f + ACCEL * (2.4 if k.boost_t > 0.0 else 1.0) * dt)
			else:
				f = maxf(top, f - 14.0 * dt)
		elif brake:
			if f > 0.5:
				f -= BRAKE * dt
			else:
				f = maxf(-maxv * 0.35, f - ACCEL * 0.6 * dt)
		else:
			f = move_toward(f, 0.0, 7.0 * dt)
			if f > top:
				f = maxf(top, f - 14.0 * dt)
	else:
		f = move_toward(f, 0.0, (40.0 if k.flip_t > 0.0 else 16.0) * dt)
	if not flying:
		l *= exp(-(DRIFT_GRIP if k.drift != 0 else GRIP) * grip * dt)
	k.vel = fwd * f + side * l
	k.f = f
	k.pos += k.vel * dt
	# where on the track
	var old_lap := lap_of(k)
	var best := _nearest(k.idx, k.pos)
	var move := _wrap_i(best - k.idx, n)
	k.idx = best
	var sp: Vector3 = track.pos[best]
	var sdir: Vector2 = track.dir[best]
	var sright: Vector2 = track.right[best]
	var rel := k.pos - Vector2(sp.x, sp.z)
	var along := rel.dot(sdir) / float(track.step)
	k.d = rel.dot(sright)
	k.prog += move
	k.along = along
	var half: float = track.half
	k.shake = move_toward(k.shake, (float(lies.shake) + (0.3 if k.offroad else 0.0)) * clampf(absf(k.f) / 18.0, 0.0, 1.0) if k.air < 0.12 else 0.0, dt * 6.0)
	var near: int = _near[best]      # bit 1 = a sticky patch close, 2 = a pad
	var down := k.air < 0.12         # on its wheels
	if not _lie(k, best + clampf(along, -1.0, 1.0), k.vel.dot(sdir), dt):
		return
	if not track.loops.is_empty() and k.f > 0.0 and k.air < 0.3 and track.rail[posmod(best + 1, n)] == 1 and track.rail[best] == 0 and along > -0.5:
		k.loop_s = float(best) + clampf(along, 0.0, 0.99)
		k.drift = 0
		k.charge = 0.0
		events.append(["loop", k.id, 0])
	k.offroad = false
	if track.fall[best] == 1:
		if absf(k.d) > half + 0.9 and k.air < 0.25:
			_fall(k)
			return
	else:
		k.offroad = absf(k.d) > half and down
		if absf(k.d) > float(track.lims[best]) - NOSE - 0.8:      # (lims: narrower where the road climbs)
			var room := float(track.lims[best]) - NOSE * absf(fwd.dot(sright))
			if absf(k.d) > room:
				_wall(k, sp, sdir, sright, room, rel, maxv, dt, 0.5 if int(track.surf[best]) > 0 else 0.82)
			elif absf(k.d) > room - 0.8 and fwd.dot(sright) * signf(k.d) > 0.3:
				_along(k, sdir, sright, dt)      # it bounced off a hand's breadth: still facing the bumpers, keep turning
	# pads, sticky patches
	k.mud = false
	if near & 1 and down:
		for z in track.mud:
			if (z.pos as Vector2).distance_to(k.pos) < float(z.r) + 0.5:
				_wade(k, str(z.kind))
	if near & 2 and down:
		for b in track.boosts:
			var off := _wrap_i(k.idx - int(b.i), n)
			if off >= 0 and off + along <= PAD_L and absf(k.d - float(b.d)) < PAD_W:
				if k.boost_t < 0.5:
					events.append(["pad", k.id, 0])
				_boost(k, 0.9, 0.35)
	# wrong way
	if fwd.dot(road_dir(k)) < -0.3 and absf(k.f) > 3.0:
		k.wrong_t += dt
	else:
		k.wrong_t = 0.0
	if k.human:
		_needle(k, dt)
	if not k.finished:
		_checkpoints(k)
	# laps
	var new_lap := lap_of(k)
	if new_lap > old_lap and new_lap > 0 and not k.finished:      # (0 = over the start line: no lap is done yet)
		if new_lap >= laps:
			_finish(k)
		else:
			events.append(["lap", k.id, new_lap + 1])

## How steep the road is at sample i, up (+) or down; nothing at a jump or beside a hole.
func slope(i: int) -> float:
	var n: int = track.n
	var a := posmod(i - 1, n)
	var b := posmod(i + 1, n)
	if track.hole[a] or track.hole[i] or track.hole[b] or track.rail[a] or track.rail[b] or i == int(track.seam) or a == int(track.seam):
		return 0.0
	return clampf((track.pos[b].y - track.pos[a].y) / (2.0 * float(track.step)), -0.8, 0.8)

## Through something spilt: what ran out of a cup spins you round (owner 2027-01-01), soap and puddles make you swim,
## honey, jam, mud and cobwebs hold you back.
func _wade(k: Kart, kind: String) -> void:
	match kind:
		"juice", "milk", "coffee", "soda":
			if absf(k.f) > 7.0 and hit(k, "spin", -1):
				events.append(["spill", k.id, kind])
		"soap", "puddle":
			if k.slip_t <= 0.0 and absf(k.f) > 7.0:
				events.append(["slip_on", k.id, kind])
			k.slip_t = maxf(k.slip_t, 0.75 if kind == "soap" else 0.45)
			k.mud = kind == "puddle"
		_:
			k.mud = true

## Once round a loop: the track holds the car, only its speed and its lane are its own. It always gets round.
func _ride_loop(k: Kart, dt: float) -> void:
	var n: int = track.n
	var i := int(k.loop_s)
	var up: Vector3 = Tracks.up_at(track, k.loop_s)
	var rising := clampf((track.pos[posmod(i + 1, n)].y - track.pos[posmod(i, n)].y) / float(track.step), -1.0, 1.0)
	var maxv := k.top * k.speed_mul * k.skill
	var top := maxv * (1.0 + (k.boost_k if k.boost_t > 0.0 else 0.0))
	k.f = clampf(k.f + ((ACCEL if k.in_gas and k.f < top else -3.0) - GRAV * 0.45 * rising) * dt, Tracks.LOOP_MIN, maxv * 1.4)
	k.d = clampf(k.d + clampf(k.in_steer, -1.0, 1.0) * 7.0 * dt, -float(track.half) + 1.2, float(track.half) - 1.2)
	var before := k.loop_s
	k.loop_s += k.f * dt / float(track.step)
	k.air = 0.0
	k.offroad = false
	k.mud = false
	k.shake = 0.12
	var j := int(k.loop_s)
	_on_rail(k, up)
	if track.rail[posmod(j, n)] == 0 and j > i:          # out of it
		k.loop_s = -1.0
		k.vy = 0.0
		events.append(["loop_out", k.id, 0])
	k.prog += float(j - int(before))
	if k.human:
		_needle(k, dt)
	if not k.finished:
		_checkpoints(k)

func _on_rail(k: Kart, _up: Vector3) -> void:
	var p := Tracks.at(track, k.loop_s, k.d)
	k.idx = posmod(int(k.loop_s), int(track.n))
	k.along = k.loop_s - floorf(k.loop_s)
	k.pos = Vector2(p.x, p.z)
	k.y = p.y
	k.a = (track.dir[k.idx] as Vector2).angle()
	k.vel = (track.dir[k.idx] as Vector2) * k.f
	k.w = 0.0

func _finish(k: Kart) -> void:
	k.finished = true
	k.finish_time = snappedf(t, 0.001)      # as the other phones will hear it, or a photo finish differs
	finish_count += 1
	if k.human and _own_finish < 0.0:
		_own_finish = t
	events.append(["finish", k.id, finish_count])

## How high the ground is at sample fi: the road, its ramps, and nothing at all over a hole.
func ground(fi: float) -> float:
	if track.hole[posmod(int(floor(fi)), int(track.n))] == 1:
		return -1000.0
	return Tracks.at(track, fi, 0.0).y

## Gravity and the ground: a car rides up what it meets and flies off what drops away. False when it is gone.
func _lie(k: Kart, fi: float, speed: float, dt: float) -> bool:
	var g := ground(fi)
	k.vy -= GRAV * dt
	k.y += k.vy * dt
	if k.y <= g:
		if g - k.y > 1.5:            # nose first into the far side of a hole
			_fall(k)
			return false
		if k.air > 0.35:
			events.append(["land", k.id, k.air])
		k.y = g
		k.air = 0.0
		k.leapt = false
		# it climbs as fast as the road under it does (looked at just behind: the lip of a ramp must not count)
		var was := ground(fi - 0.5 * signf(speed))
		k.vy = clampf((g - was) / (0.5 * float(track.step)) * absf(speed), -30.0, 12.0) if was > -900.0 else 0.0
	else:
		if k.y - g > 0.22:
			if (k.air == 0.0 and k.vy > 2.5) or (k.air <= 0.24 and k.air + dt > 0.24 and not k.leapt):      # off a ramp, or off an edge
				events.append(["jump", k.id, 0])
				k.leapt = true
			k.air += dt
		if g < -900.0 and k.y < (track.pos[k.idx] as Vector3).y - 1.4:
			_fall(k)
			return false
	return true

func _fall(k: Kart) -> void:
	k.fall_t = 1.3
	k.air = 0.0
	k.drift = 0
	k.boost_t = 0.0
	events.append(["fall", k.id, 0])

## The main sample nearest to p, looked for close to `from` only (the figure of eight crosses itself).
func _nearest(from: int, p: Vector2, back: int = 2, ahead: int = 5) -> int:
	var best := from
	var best_d := INF
	for j in range(-back, ahead):
		var i := posmod(from + j, int(track.n))
		var q: Vector3 = track.pos[i]
		var dd := Vector2(q.x, q.z).distance_squared_to(p)
		if dd < best_d:
			best_d = dd
			best = i
	return best

## Which way the road runs under this car.
func road_dir(k: Kart) -> Vector2:
	return track.dir[k.idx]

## A point `ahead` samples further on, d units right of the middle.
func ahead_of(k: Kart, ahead: float, d: float) -> Vector3:
	return Tracks.at(track, k.idx + ahead, d)

# ---------- Knockout ----------

## Samples from the start line to checkpoint i (0..): karts - 1 of them share the race evenly, the last is the finish.
func ko_at(i: int) -> float:
	return race_len() * (i + 1) / maxi(karts.size() - 1, 1)

func ko_alive() -> int:
	var c := 0
	for k in karts:
		if not k.out:
			c += 1
	return c

## Online one phone judges (the host's, or the one that stood in for it): the others see the karts a moment late and
## would put out another one. Its verdicts travel with every message, so a lost one does no harm.
var ko_judge := true
var ko_log: Array = []       # [kart, race clock] in the order they went out
const KO_WAIT := 0.35
var _ko_seen := -1.0

func net_ko(list: Array) -> void:
	for i in range(ko_log.size(), list.size()):
		if list[i] is Array and list[i].size() >= 2 and int(list[i][0]) >= 0 and int(list[i][0]) < karts.size() and not karts[int(list[i][0])].out and ko_alive() >= (2 if rule == "ko" else 1):
			_put_out(karts[int(list[i][0])], float(list[i][1]))

func _knockout() -> void:
	var alive := ko_alive()
	if alive < 2 or not ko_judge:
		return
	var line := ko_at(ko_next)
	var through := 0
	var last: Kart = null
	for k in karts:
		if k.out:
			continue
		if k.finished or k.prog + k.along >= line:
			through += 1
		if last == null or _ahead(last, k):
			last = k
	if through < alive - 1:
		return
	if net and alive == 2:      # over the finish: a rival who was there first may still be on the way in a message
		if _ko_seen < 0.0:
			_ko_seen = t
		if t < _ko_seen + KO_WAIT:
			return
	_put_out(last, t)

func _put_out(last: Kart, at: float) -> void:
	var alive := ko_alive()
	ko_log.append([last.id, snappedf(at, 0.001)])
	ko_next += 1
	last.out = true
	last.finish_time = snappedf(at, 0.001)
	last.fall_t = 999.0     # nothing on the track sees it any more
	last.boost_t = 0.0
	last.drift = 0
	show_t = CAT_SHOW
	hunter.mode = "leap"
	hunter.u = 0.0
	hunter.prey = last.id
	hunter.s0 = hunter.s
	hunter.d0 = hunter.d
	events.append(["knocked", last.id, alive])
	_rank()
	if alive == 2 and rule == "ko":
		for k in karts:
			if not k.out and not k.finished:
				k.finished = true
				k.finish_time = snappedf(at, 0.001)
				finish_count += 1
				events.append(["finish", k.id, 1])

# ---------- the cat ----------

## The last car still running: the one the cat is after.
func _hindmost() -> Kart:
	var last: Kart = null
	for k in karts:
		if not k.out and not k.finished and (last == null or k.prog + k.along < last.prog + last.along):
			last = k
	return last

## One step of the cat. In a Cat Chase it runs at its own pace, a little below what a clean lap makes: a mistake lets it
## come closer, a good line shakes it off, and it never falls so far back that you could forget it. In a Knockout it keeps
## just behind the last car and leaps when that one is last at a checkpoint (_knockout). Nobody is caught in the blink
## after a hit or a fall. Online one phone judges (ko_judge); on the others the cat stops short of the car.
func _hunt(dt: float) -> void:
	var h := hunter
	var step_: float = track.step
	h.u += dt
	var last := _hindmost()
	h.after = last.id if last != null else -1
	h.gap = (last.prog + last.along - h.s) * step_ if last != null else 99.0
	match h.mode:
		"wait":
			if t > CAT_WAIT:
				_cat_does("run")
				events.append(["cat_go", -1, 0])
		"leap":
			var p: Kart = karts[h.prey]
			p.pos += p.vel * dt            # it rolls on for the moment it has left
			p.vel *= exp(-3.0 * dt)
			var u := clampf(h.u / CAT_LEAP, 0.0, 1.0)
			h.s = lerpf(h.s0, p.prog + p.along - 4.5 / step_, u)      # (the car ends up between its paws)
			h.d = lerpf(h.d0, p.d, u)
			if u >= 1.0:
				_cat_does("eat")
				events.append(["gulp", h.prey, 0])
		"eat":
			h.f = 0.0
			if h.u > CAT_MEAL:
				_cat_does("run")
		"run":
			if last == null:
				_cat_does("sit")
				return
			var top := last.top
			var sated: int = CAT_EATS[speed_class]
			var due := sated * clampf(h.s / (race_len() * 0.86), 0.0, 1.0) + 0.35
			var lies: Dictionary = Tracks.SURF[track.surfs[track.surf[posmod(int(h.s), int(track.n))]]]
			var want := top * cat_k * (float(CAT_PACE[speed_class]) + clampf((due - ko_log.size()) * CAT_HUNGER, -0.14, 0.24)) * lerpf(1.0, float(lies.top), 0.8)
			if rule == "ko":
				want = maxf(last.f, 6.0) + (h.gap - CAT_NEAR) * 1.2
			elif h.gap > CAT_FAR:
				want = maxf(want, last.f + (h.gap - CAT_FAR) * 0.9 + 2.0)
			h.f = move_toward(h.f, clampf(want, 0.0, top * 1.7), 30.0 * dt)
			var held: bool = rule == "ko" or not ko_judge or last.safe_t > 0.0 or last.fall_t > 0.0 or (not last.human and ko_log.size() >= sated)
			var to := h.s + h.f * dt / step_
			var close := last.prog + last.along - (CAT_BITE + 3.5) / step_
			if held and to > close:
				to = maxf(h.s, close)
				h.f = minf(h.f, maxf(last.f, 0.0))
			if bool(track.open):          # it does not fit through the mouse hole
				to = minf(to, float(track.finish) - 6.5)
				if to <= h.s:
					h.f = 0.0
					if h.gap > 24.0:
						_cat_does("sit")
			h.s = maxf(h.s, to)
			if track.rail[posmod(int(h.s), int(track.n))] == 1:       # it does not go round a loop: it walks past below
				h.s += 2.0 * h.f * dt / step_
			h.d = lerpf(h.d, clampf(last.d, -4.0, 4.0) * 0.8, 1.0 - exp(-2.2 * dt))
			if not held and (last.prog + last.along - h.s) * step_ < CAT_BITE:
				_put_out(last, t)
		"sit":
			h.f = 0.0

func _cat_does(mode: String) -> void:
	hunter.mode = mode
	hunter.u = 0.0

# ---------- Coin Rush ----------

## Coins all round the lap in lines that swing across the road, five in a heap here and there, a trail through every
## hidden shortcut.
func _lay_coins() -> void:
	var n: int = track.finish
	var lane := 0.0
	var i := 12
	while i < n - 6:
		var to := rng.randf_range(-0.36, 0.36) * float(track.width)
		var run := rng.randi_range(7, 11)
		for j in run:
			if i < n - 6:
				_coin(Tracks.at(track, i, lerpf(lane, to, float(j) / run)), i, 1)
				i += 3
		lane = to
		if rng.randf() < 0.45 and i < n - 12:
			for side in [-1.0, 0.0, 1.0]:
				_coin(Tracks.at(track, i, -to + side * 1.5), i, 1 if side != 0.0 else 5)
		i += rng.randi_range(4, 9)

func _coin(p: Vector3, i: int, v: int) -> void:
	if not _coin_at.has(i):
		_coin_at[i] = []
	_coin_at[i].append(coins.size())
	coins.append({"pos": p, "i": i, "v": v, "got": false})

func _grab_coins(k: Kart) -> void:
	for off in range(-4, 5):
		for ci in _coin_at.get(posmod(k.idx + off, int(track.n)), []):
			var c: Dictionary = coins[ci]
			var p: Vector3 = c.pos
			if not c.got and Vector2(p.x, p.z).distance_squared_to(k.pos) < 2.3 * 2.3 and absf(p.y - k.y) < 3.0:
				c.got = true
				coins_got += int(c.v)
				events.append(["coin", k.id, [ci, int(c.v)]])

func _wrap_i(v: int, n: int) -> int:
	v = posmod(v, n)
	return v - n if v > n / 2 else v

func _clamp_side(k: Kart, sp: Vector3, sdir: Vector2, sright: Vector2, limit: float, rel: Vector2) -> void:
	if absf(k.d) <= limit:
		return
	var s := signf(k.d)
	k.pos = Vector2(sp.x, sp.z) + sdir * rel.dot(sdir) + sright * (s * limit)
	var out := k.vel.dot(sright) * s
	if out > 0.0:
		k.vel -= sright * (s * out * 1.4)
	k.d = s * limit

const NOSE := 1.4      # metres from a kart's middle to its nose: it stops at a wall, not the middle

## Against a wall (owner 2026-12-27: "you can kinda get stuck there, clipping into the far side"). Until then a kart that
## met it head on stood there for good: no speed, so no steering, and the wall took 18% of its speed every frame. Now the
## knock costs what it was worth, along the wall it scrapes at about half speed, and the nose is turned along the wall:
## the way it points, or with the race when it stands square to it.
## The side walls of the track are smooth: they guide (`keep` = the share of its speed it may scrape along with).
func _wall(k: Kart, sp: Vector3, sdir: Vector2, sright: Vector2, room: float, rel: Vector2, maxv: float, dt: float, keep: float = 0.5) -> void:
	var s := signf(k.d)
	var hit := k.vel.dot(sright) * s
	_clamp_side(k, sp, sdir, sright, room, rel)
	if hit > 1.5 and absf(k.f) > 8.0:
		events.append(["wall", k.id, 0])
	if hit > 0.0:
		k.vel *= 1.0 - (1.0 - keep) * clampf(hit / 22.0, 0.0, 1.0)
	var slow := maxv * keep
	if k.vel.length() > slow:
		k.vel = k.vel.normalized() * maxf(slow, k.vel.length() - 34.0 * dt)
	_along(k, sdir, sright, dt)

## Turns the nose along the wall the kart is at.
func _along(k: Kart, sdir: Vector2, sright: Vector2, dt: float) -> void:
	var s := signf(k.d)
	var fwd := Vector2.from_angle(k.a)
	var into := fwd.dot(sright) * s
	if into > -0.04 and not k.in_brake and k.spin_t <= 0.0 and k.flip_t <= 0.0:
		var along := fwd.dot(sdir)
		var way := sdir * (signf(along) if absf(along) > 0.35 else 1.0) - sright * (s * 0.08)
		k.a = rotate_toward(k.a, way.angle(), (1.2 + 3.0 * clampf(into, 0.0, 1.0)) * dt)

## Laps finished so far (0 on the first lap).
func lap_of(k: Kart) -> int:
	if bool(track.open):
		return -1 if k.prog < 0.0 else (1 if k.prog >= float(track.finish) else 0)
	return int(floor(k.prog / float(track.n))) if k.prog >= 0.0 else -1

func _respawn(k: Kart) -> void:
	# past a hole, not in front of it: from a standing start nobody would clear it
	var i := k.idx
	while track.hole[i] == 1 or track.hole[posmod(i + 1, int(track.n))] == 1 or track.rail[i] == 1:
		i = posmod(i + 1, int(track.n))
	if i != k.idx:
		i = posmod(i + 2, int(track.n))
	k.prog += _wrap_i(i - k.idx, int(track.n))
	k.idx = i
	var p := Tracks.at(track, i, 0.0)
	k.pos = Vector2(p.x, p.z)
	k.y = p.y
	k.vy = 0.0
	k.air = 0.0
	k.a = road_dir(k).angle()
	k.vel = Vector2.ZERO
	k.f = 0.0
	k.d = 0.0
	k.safe_t = 1.5
	k.loop_s = -1.0
	k.slip_t = 0.0
	events.append(["respawn", k.id, 0])

# ---------- the animals ----------

func _beasts_meet() -> void:
	for b in beasts:
		if b.has("go"):
			_wakes(b)
		var slug: bool = str(b.kind) == "slug"
		var close: Array = []
		for k in karts:
			if not k.remote and k.fall_t <= 0.0 and k.loop_s < 0.0 and k.pos.distance_to(b.pos) < float(b.reach) + 4.0:
				if slug and k.air < 0.12 and Beasts.slimy(b, t, k.idx + k.along, k.d):
					if k.slip_t <= 0.0 and absf(k.f) > 7.0:
						events.append(["slip_on", k.id, "slime"])
					k.slip_t = maxf(k.slip_t, 0.6)
				if k.beast_t <= 0.0:
					close.append(k)
		if close.is_empty():
			continue
		for c in Beasts.touch(b, t):
			var at := Vector2(c[0], c[1])
			for k in close:
				if k.beast_t <= 0.0 and absf(k.y - float(c[5])) < LOW and k.pos.distance_to(at) < float(c[2]) + KART_R * 0.75:
					_beast_hits(k, b, c, at)

func _beast_hits(k: Kart, b: Dictionary, c: Array, at: Vector2) -> void:
	var away := (k.pos - at).normalized() if k.pos.distance_to(at) > 0.01 else -Vector2.from_angle(k.a)
	match str(c[3]):
		"knock":                     # an ant: it tumbles and gets up again, the car loses a little speed
			b.down[int(c[4])] = t
			k.vel *= 0.72
			k.beast_t = 0.14
			events.append(["ant", k.id, [int(b.id), int(c[4])]])
		"bounce":                    # a hard shell: thrown back, nothing worse
			var into := -k.vel.dot(away)
			k.vel += away * (maxf(into, 0.0) * 1.35 + 5.0)
			k.beast_t = 0.9
			k.drift = 0
			k.charge = 0.0
			events.append(["boing", k.id, int(b.id)])
		_:
			if hit(k, str(c[3]), -1):
				k.vel = away * 9.0 + k.vel * 0.25
				events.append(["beast", k.id, int(b.id)])
			k.beast_t = 0.6

## Most of the house waits: the spider above the road, the heap of oranges, the dog. Each starts when the first person is
## so many seconds away ("lead"), once in the race; what crosses the road (Beasts.AGAIN) once on every lap.
func _wakes(b: Dictionary) -> void:
	if float(b.go) >= 0.0:
		if Beasts.over(b, t) and str(b.kind) in Beasts.AGAIN:
			b.go = -1.0
			Beasts.turn_round(b)
		return
	if int(b.count) > 0 and not (str(b.kind) in Beasts.AGAIN):
		return
	for k in karts:
		if (k.human or _humans() == 0) and not k.finished and not k.out and k.prog > 0.0:
			var ahead: float = float(b.lead) * maxf(k.f, 14.0) / float(track.step) + 2.0
			var goal: float = float(b.lap) * int(track.n) + int(b.i) - ahead
			if k.prog >= goal + ahead + 2.0:      # taken up again past it: the next lap then
				b.lap = lap_of(k) + 1
			elif k.prog >= goal:
				Beasts.wake(b, t)
				b.lap = lap_of(k) + 1
				events.append(["wakes", k.id, int(b.id)])
				return

# ---------- karts meeting ----------

func _karts_meet() -> void:
	for i in karts.size():
		var a: Kart = karts[i]
		if a.fall_t > 0.0:
			continue
		for j in range(i + 1, karts.size()):
			var b: Kart = karts[j]
			if b.fall_t > 0.0 or absf(a.y - b.y) > 2.5:
				continue
			var gap := b.pos - a.pos
			var dist := gap.length()
			if dist >= KART_R * 2.0 or dist < 0.001:
				continue
			if a.remote and b.remote:
				continue
			# a kart another phone drives does not give way here: its own phone moves it
			var wa := 0.0 if a.remote else (1.0 if b.remote else 0.5)
			var wb := 1.0 - wa
			var nrm := gap / dist
			var push := KART_R * 2.0 - dist
			a.pos -= nrm * push * wa
			b.pos += nrm * push * wb
			var rel := (b.vel - a.vel).dot(nrm)
			if rel < 0.0:
				a.vel += nrm * rel * wa
				b.vel -= nrm * rel * wb
				if rel < -4.0:
					events.append(["bump", a.id, b.id])

## Slipstream: sit close behind another kart for a moment and you are pulled past it.
func _drafts(dt: float) -> void:
	for k in karts:
		if k.remote:
			continue
		k.drafting = false
		k.draft_of = -1
		if k.fall_t > 0.0 or k.f < k.top * 0.6 or k.boost_t > 0.0:
			k.draft_t = maxf(0.0, k.draft_t - dt * 2.0)
			continue
		var fwd := Vector2(cos(k.a), sin(k.a))
		for o in karts:
			if o == k or o.fall_t > 0.0 or absf(o.y - k.y) > 2.5 or o.f < o.top * 0.4:
				continue
			var rel: Vector2 = o.pos - k.pos
			var ahead := rel.dot(fwd)
			if ahead > 3.0 and ahead < 18.0 and absf(rel.dot(Vector2(-fwd.y, fwd.x))) < 1.9:
				k.drafting = true
				if k.draft_of < 0 or k.pos.distance_squared_to(o.pos) < k.pos.distance_squared_to(karts[k.draft_of].pos):
					k.draft_of = o.id
		if k.drafting:
			k.draft_t += dt
			if k.draft_t >= 1.4:
				k.draft_t = 0.0
				_boost(k, 1.2, 0.3)
				events.append(["slip", k.id, 0])
		else:
			k.draft_t = maxf(0.0, k.draft_t - dt * 2.0)

## Something hits a kart. Returns true when it took effect (the blink after a hit or a fall stops it).
func hit(k: Kart, kind: String, by: int) -> bool:
	if k.remote:
		return false   # its own phone decides (and tells us: net_hit)
	if k.safe_t > 0.0 or k.fall_t > 0.0:
		return false
	if kind == "flip":
		k.flip_t = 1.3
		k.safe_t = 2.4
	else:
		k.spin_t = 1.0
		k.safe_t = 2.0
	k.drift = 0
	k.charge = 0.0
	k.boost_t = 0.0
	events.append([kind, k.id, by])
	if net:
		net_out.append(["hit", {"k": k.id, "kind": kind, "by": by}])
	return true

# ---------- online ----------
# Each phone drives its own kart for real and tells the others where it is a few times a second
# (net_pack -> net_apply); in between they predict it from its speed and turn rate. The host's
# phone also drives the computer karts. Whether an animal hits a kart is decided on that kart's own phone, which tells
# the rest (net_hit); who the cat eats, on the judge's (ko_judge). The game script carries the messages.

## Call after setup(): `owned` = ids of the karts this phone drives; the rest become `remote`.
func net_setup(owned: Array) -> void:
	net = true
	ko_judge = 0 in owned
	for k in karts:
		k.remote = not (k.id in owned)
		k.n_pos = k.pos
		k.n_a = k.a

## The host's phone is gone in mid-race: this phone (the first person still there) drives the computer's karts on
## from where they are. release() hands them back when the host returns.
func adopt(first: int) -> void:
	ko_judge = true
	for i in range(first, karts.size()):
		var k: Kart = karts[i]
		if k.remote and not k.finished and not k.out:
			k.remote = false
			k.gone = false
			k.n_age = 0.0
			k.f = maxf(k.f, 0.0)

func release(first: int) -> void:
	ko_judge = false
	for i in range(first, karts.size()):
		karts[i].remote = true
		karts[i].n_age = 0.0
		karts[i].n_pos = karts[i].pos
		karts[i].n_a = karts[i].a
		karts[i].n_vel = karts[i].vel

# ---------- a race kept in the middle (a long one takes five minutes) ----------

const _KEPT := ["t", "finish_count", "ko_next", "coins_got", "time_left"]

func snapshot() -> Dictionary:
	var out := {"karts": [], "cat": [hunter.s, hunter.d, hunter.f, hunter.mode, hunter.u, hunter.prey], "got": [], "ko": ko_log.duplicate(true), "firsts": [], "shape": Tracks.VERSION}
	for c in check_first:
		out.firsts.append([c, check_first[c]])
	for key in _KEPT:
		out[key] = get(key)
	for k in karts:
		var d := {}
		for p in k.get_property_list():
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var v = k.get(p.name)
				d[p.name] = [v.x, v.y] if v is Vector2 else v
		out.karts.append(d)
	for i in coins.size():
		if coins[i].got:
			out.got.append(i)
	return out

## Puts a race kept by snapshot() back (after the same setup()). False, and nothing changed, when it does not fit.
func restore(d: Dictionary) -> bool:
	if int(d.get("shape", 1)) != Tracks.VERSION:     # half a race on a lap of another length: it starts again
		return false
	if not d.get("karts") is Array or (d.karts as Array).size() != karts.size():
		return false
	for key in _KEPT:
		if not d.has(key):
			return false
		set(key, int(d[key]) if get(key) is int else float(d[key]))
	for i in karts.size():
		var k: Kart = karts[i]
		for key in d.karts[i]:
			var now = k.get(key)
			var v = d.karts[i][key]
			if now is Vector2:
				k.set(key, Vector2(float(v[0]), float(v[1])))
			elif now is bool:
				k.set(key, bool(v))
			elif now is int:
				k.set(key, int(v))
			elif now is float:
				k.set(key, float(v))
		k.idx = posmod(k.idx, int(track.n))
	for f in d.get("firsts", []):
		check_first[int(f[0])] = float(f[1])
	if not d.has("firsts"):     # kept before there were checkpoints: they count as passed, in silence
		for k in karts:
			while k.check < laps * (track.checks.size() + 1) and k.prog >= _check_goal(k.check):
				k.check += 1
	ko_log = (d.get("ko", []) as Array).duplicate(true)
	var c: Array = d.get("cat", [])
	if hunter.on and c.size() == 6:
		hunter.s = float(c[0])
		hunter.d = float(c[1])
		hunter.f = float(c[2])
		hunter.mode = str(c[3])
		hunter.u = float(c[4])
		hunter.prey = int(c[5])
		hunter.s0 = hunter.s
		hunter.d0 = hunter.d
	for i in d.get("got", []):
		if int(i) < coins.size():
			coins[int(i)].got = true
	_rank()
	return true

## Where this phone's karts are now, for the others.
func net_pack() -> Array:
	var out: Array = []
	for k in karts:
		if k.remote:
			continue
		out.append([k.id, snappedf(k.pos.x, 0.01), snappedf(k.pos.y, 0.01), snappedf(k.a, 0.001),
			snappedf(k.vel.x, 0.01), snappedf(k.vel.y, 0.01), snappedf(k.w, 0.01), k.idx, snappedf(k.prog, 0.01),
			snappedf(k.in_steer, 0.01), k.drift, snappedf(k.charge, 0.01), snappedf(k.spin_t, 0.01), snappedf(k.flip_t, 0.01),
			snappedf(k.fall_t, 0.01), 0, snappedf(k.y, 0.01), snappedf(k.boost_t, 0.01),
			snappedf(k.vy, 0.01), snappedf(k.safe_t, 0.01), 1 if k.finished else 0, snappedf(k.finish_time, 0.001), snappedf(k.hop_t, 0.01)])
	return out

func net_apply(list: Array) -> void:
	for raw in list:
		if raw is Array and raw.size() > 0 and int(raw[0]) >= 0 and int(raw[0]) < karts.size() and karts[int(raw[0])].out:
			continue
		if not (raw is Array) or (raw as Array).size() < 23:
			continue
		var id := int(raw[0])
		if id < 0 or id >= karts.size():
			continue
		var k: Kart = karts[id]
		if not k.remote:
			continue
		k.n_pos = Vector2(float(raw[1]), float(raw[2]))
		k.n_a = float(raw[3])
		k.n_vel = Vector2(float(raw[4]), float(raw[5]))
		k.n_w = float(raw[6])
		k.n_age = 0.0
		k.gone = false
		var on := posmod(int(raw[7]), int(track.n))
		if track.rail[on] == 1:
			var at := float(on) + NET_LAG * Vector2(float(raw[4]), float(raw[5])).length() / float(track.step)
			k.loop_s = at if k.loop_s < 0.0 or absf(at - k.loop_s) > 8.0 else lerpf(k.loop_s, at, 0.3)
		if absi(_wrap_i(on - k.idx, int(track.n))) > 6:
			k.idx = on
		k.prog = float(raw[8])
		k.in_steer = float(raw[9])
		k.drift = int(raw[10])
		k.charge = float(raw[11])
		k.spin_t = float(raw[12])
		k.flip_t = float(raw[13])
		k.fall_t = float(raw[14])
		k.y = float(raw[16])
		k.boost_t = float(raw[17])
		k.vy = float(raw[18])
		k.safe_t = float(raw[19])
		k.hop_t = float(raw[22])
		if int(raw[20]) == 1 and not k.finished:
			k.finished = true
			k.finish_time = snappedf(float(raw[21]), 0.001)
			finish_count += 1
			events.append(["finish", k.id, finish_count])

## A kart another phone drives, between its messages: carried on by its last speed and turn
## rate, and eased towards that so a late message never makes it jump.
func _ghost(k: Kart, dt: float) -> void:
	k.n_age += dt
	for key in ["spin_t", "flip_t", "fall_t", "boost_t", "safe_t", "hop_t"]:
		k.set(key, maxf(0.0, float(k.get(key)) - dt))
	if k.n_age > 6.0 and not k.gone and t > 3.0:
		k.gone = true
		k.n_vel = Vector2.ZERO
		events.append(["left", k.id, 0])
	if k.loop_s >= 0.0:
		k.f = maxf(k.n_vel.length(), Tracks.LOOP_MIN)
		k.loop_s += k.f * dt / float(track.step)
		_on_rail(k, Vector3.UP)
		if track.rail[k.idx] == 0:
			k.loop_s = -1.0
			k.n_pos = k.pos
			k.n_a = k.a
			k.n_vel = k.vel
			k.n_age = 0.0
		return
	# NET_LAG: a message is about this old when it lands (nobody's clocks are compared)
	var age := minf(k.n_age + NET_LAG, 0.8)
	var live := k.n_age < 1.5
	# the bend goes on: its velocity turns with the kart
	var want := k.n_pos + k.n_vel.rotated(k.n_w * age * 0.5) * age
	var want_a := k.n_a + k.n_w * age
	k.vel = k.n_vel.rotated(k.n_w * age) if live else Vector2.ZERO
	if k.pos.distance_to(want) > 14.0:
		k.pos = want
		k.a = want_a
	else:
		# drive on at its speed, and ease away what is left of the difference (easing alone
		# trails a moving kart by speed / rate: 3 m at full speed)
		var ease := 1.0 - exp(-8.0 * dt)
		k.pos = (k.pos + k.vel * dt).lerp(want, ease)
		k.a = lerp_angle(k.a, want_a, ease)
	k.f = k.vel.dot(Vector2(cos(k.a), sin(k.a)))
	var best := _nearest(k.idx, k.pos)
	k.idx = best
	var sp: Vector3 = track.pos[best]
	var rel := k.pos - Vector2(sp.x, sp.z)
	k.along = rel.dot(track.dir[best]) / float(track.step)
	k.d = rel.dot(track.right[best])
	# its height: the ground, unless it was in the air when it last wrote
	var g := ground(best + clampf(k.along, -1.0, 1.0))
	k.vy -= GRAV * dt
	k.y += k.vy * dt
	k.air += dt
	if k.y <= g + 0.05 and g > -900.0:
		k.y = g
		k.vy = 0.0
		k.air = 0.0

## Another phone's kart was hit: show it here.
func net_hit(p: Dictionary) -> void:
	var id := int(p.get("k", -1))
	if id < 0 or id >= karts.size() or not karts[id].remote:
		return
	var kind := str(p.get("kind", "spin"))
	var k: Kart = karts[id]
	if kind == "flip":
		k.flip_t = 1.3
	else:
		kind = "spin"
		k.spin_t = 1.0
	events.append([kind, k.id, int(p.get("by", -1))])

# ---------- places ----------

func _rank() -> void:
	if done and not word.is_empty():
		for i in word[1].size():
			karts[word[1][i]].place = i + 1
		return
	var order := karts.duplicate()
	order.sort_custom(_ahead)
	for i in order.size():
		order[i].place = i + 1

func _ahead(a: Kart, b: Kart) -> bool:
	if a.out != b.out:
		return b.out
	if a.out:
		return a.finish_time > b.finish_time or (a.finish_time == b.finish_time and a.id < b.id)    # eaten: who lasted longer
	if a.finished != b.finished:
		return a.finished
	if a.finished:
		return a.finish_time < b.finish_time if absf(a.finish_time - b.finish_time) > 0.0005 else a.id < b.id
	return a.prog + a.along > b.prog + b.along

func _end_race() -> void:
	if done:
		return
	done = true
	_done_t = t
	events.append(["over", -1, 0])

## Finishing order as kart ids (first = winner).
func results() -> Array:
	if done and not word.is_empty():
		return word[1].duplicate()
	var order := karts.duplicate()
	order.sort_custom(_ahead)
	var ids: Array = []
	for k in order:
		ids.append(k.id)
	return ids

## What the result card says about it: the time, -1 = out, -2 = not in yet. Online the word has it.
func final_time(k: Kart) -> float:
	if done and not word.is_empty():
		return float(word[2][word[1].find(k.id)])
	return -1.0 if k.out else (k.finish_time if k.finished else -2.0)

## The word: the order everybody came in, for all phones the same. Each phone's own idea of it can differ (a finish
## still on its way, the computer's karts still out there), so the phone that judges writes it down a moment after its
## race has ended (who comes in till then still gets a time), and every phone that has it sends it on with each
## message: one that got lost does no harm.
## [seat whose phone wrote it, ids with the winner first, their final_time]
var word: Array = []
var _done_t := 0.0
const WORD_T := 1.5

func net_word(seat: int) -> Array:
	if word.is_empty() and done and ko_judge and (rule == "ko" or t > _done_t + WORD_T):
		var ids := results()
		word = [seat, ids, ids.map(func(id): return snappedf(final_time(karts[id]), 0.001))]
	return word

## Another phone's word. The first one stands; should two phones have written one, the lower seat's. True = it is new.
func net_hear(w: Array) -> bool:
	if w.size() < 3 or not (w[1] is Array) or not (w[2] is Array) or w[1].size() != karts.size() or w[2].size() != karts.size():
		return false
	var ids: Array = w[1].map(func(x): return int(x))
	for k in karts:
		if not (k.id in ids):
			return false
	if not word.is_empty() and int(word[0]) <= int(w[0]):
		return false
	word = [int(w[0]), ids, w[2].map(func(x): return snappedf(float(x), 0.001))]
	return true

# ---------- the computer drivers ----------

func _think(k: Kart, dt: float) -> void:
	var n: int = track.n
	var half: float = track.half
	# rubber band: a little faster when far behind the people, a little slower far ahead
	k.speed_mul = 1.0
	if not time_trial:
		var lead := -INF
		for h in karts:
			if h.human and not h.finished:
				lead = maxf(lead, h.prog)
		if lead > -INF:
			var gap := k.prog - lead
			k.speed_mul = clampf(1.0 - gap / 900.0, 0.93, 1.07)
	# a lane across the road: wanders, dodges what lies ahead, goes for the boost pads
	k.lane_t -= dt
	if k.lane_t <= 0.0:
		k.lane_t = rng.randf_range(2.5, 6.0)
		k.lane = rng.randf_range(-1.0, 1.0) * (half - 2.5)
	if (_tick + k.id) % 6 == 0:
		_pick_lane(k, n, half)
	_steer_ai(k, dt, n, half)

func _pick_lane(k: Kart, n: int, half: float) -> void:
	for b in track.boosts:
		var off := _wrap_i(int(b.i) - k.idx, n)
		if off > 0 and off < 14 and absf(float(b.d) - k.d) < (3.0 + speed_class):
			k.lane = float(b.d)
			break
	for z in track.mud:
		var off := _wrap_i(int(z.i) - k.idx, n)
		if off > 0 and off < 12:
			_steer_clear(k, float(z.d), float(z.r) + 1.0, half)
	# the animals: where they will be when this car gets there (the better drivers look more carefully)
	k.wait = false
	for b in beasts:
		var off := _wrap_i(int(b.i) - k.idx, n)
		if off < -4 - int(float(b.reach) / 4.0 if str(b.kind) in ["roach", "slug"] else 0.0) or off > 22 + (20 if str(b.kind) == "roller" else 0):
			continue
		var eta: float = clampf(off * float(track.step) / maxf(k.f, 8.0), 0.0, 1.6)
		var moves: bool = str(b.kind) in ["roller", "roach", "slug", "ladybug"]      # along the road: seen from the car, not from its spot
		if moves:
			eta = 0.45
		var from := k.idx if moves else int(b.i)
		var sp: Vector3 = track.pos[from]
		for c in Beasts.touch(b, t + eta):
			var rel := Vector2(c[0], c[1]) - Vector2(sp.x, sp.z)
			var cd := rel.dot(track.right[from])
			if absf(cd) > half + 2.0 or absf(float(c[5]) - k.y) > 6.0:
				continue
			var ahead: float = (0.0 if moves else off * float(track.step)) + rel.dot(track.dir[from])
			if ahead < 1.0 or ahead > 46.0:
				continue
			if float(c[2]) > half - 2.5:
				k.wait = k.wait or ahead < 26.0      # too big to go round: let it pass
			else:
				_steer_clear(k, cd, float(c[2]) + 1.7, half)

## Moves this driver's lane so that it passes `at` (units right of the middle) by at least `room`.
func _steer_clear(k: Kart, at: float, room: float, half: float) -> void:
	if absf(at - k.lane) >= room:
		return
	var left := at - room
	var right := at + room
	var edge := half - 1.2
	if left < -edge:
		k.lane = minf(right, edge)
	elif right > edge:
		k.lane = maxf(left, -edge)
	else:
		k.lane = left if absf(left - k.d) < absf(right - k.d) else right
	k.lane_t = maxf(k.lane_t, 0.8)

func _steer_ai(k: Kart, dt: float, n: int, half: float) -> void:
	var look := 3.0 + absf(k.f) * 0.2
	var tp := ahead_of(k, look, k.lane)
	var want := (Vector2(tp.x, tp.z) - k.pos).angle()
	if k.loop_s >= 0.0:
		k.in_steer = clampf((k.lane - k.d) * 0.5, -1.0, 1.0)
		k.in_gas = true
		k.in_brake = false
		k.in_drift = false
		return
	if not track.loops.is_empty() and (track.rail[posmod(k.idx + int(look) + 1, n)] == 1 or track.rail[posmod(k.idx + 2, n)] == 1):      # a loop ahead: straight into it
		want = road_dir(k).angle() + clampf((k.lane - k.d) * 0.12, -0.4, 0.4)
	var diff := wrapf(want - k.a, -PI, PI)
	k.in_steer = clampf(diff * 3.0, -1.0, 1.0)
	# brake for the tightest bend in sight
	var maxc := 0.0
	var sum := 0.0
	for j in range(2, int(look * 2.2) + 2):
		var c: float = track.curv[posmod(k.idx + j, n)]
		maxc = maxf(maxc, absf(c))
		if j < 10:
			sum += c
	var ground_: Dictionary = Tracks.SURF[track.surfs[track.surf[posmod(k.idx + 4, n)]]]
	var safe := 1.5 * (0.5 + 0.5 * float(ground_.grip)) * float(ground_.turn) / maxf(maxc, 0.001)
	if k.drift != 0:
		safe *= 1.25
	if k.wait:
		safe = minf(safe, 7.0)
	if k.finished and bool(track.open):      # home and dry: roll out behind the mouse hole, the first in the farthest
		safe = minf(safe, maxf(0.0, (float(track.finish) + 27.0 - k.place * 3.4 - k.prog) * 0.9))
	k.in_gas = k.f < safe
	k.in_brake = k.f > safe * 1.2 + 0.6
	# drift through long bends (the better drivers), never where the road is raised
	var bend := sum / 8.0
	var here: float = track.curv[posmod(k.idx + 3, n)]
	if track.fall[posmod(k.idx + 8, n)] == 1 or track.fall[k.idx] == 1:
		k.in_drift = false
	elif k.drift == 0:
		k.in_drift = speed_class > 0 and k.slip_t <= 0.0 and absf(bend) > 0.019 and signf(bend) == signf(k.in_steer) and absf(k.in_steer) > 0.3 and absf(k.d) < half - 2.0
	else:
		k.in_drift = absf(here) > 0.0095 and signf(here) == float(k.drift) and absf(k.d) < half - 1.0

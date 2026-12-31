extends RefCounted

## Road Rage: the race, as pure logic (no Nodes; tools/test_road_rage.gd races it headless).
## Karts live on the track's x-z plane and take their height from the centre line. Each step:
## inputs (people or the computer drivers) -> driving (grip, drifting, boosts) -> the track
## (road, shoulder, barriers, falls, pads, boxes, mud) -> karts and items meeting -> places.
## Things the screen should show or play go into `events` as [name, kart id, extra]; the game
## empties the list every frame.

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")

# ---- items (index = id) ----
const NITRO := 0
const TRIPLE := 1
const SEEKER := 2
const BOUNCER := 3
const OIL := 4
const DECOY := 5
const SHIELD := 6
const RAGE := 7
const STORM := 8
const SKYFALL := 9
const ITEM_NAMES := ["Nitro", "Triple Nitro", "Seeker", "Bouncer", "Oil Slick", "Decoy Crate", "Bubble Shield", "RAGE", "Storm", "Skyfall"]
## Which items a box gives, by where you are in the race: the leader gets small defensive
## things, the back of the field gets the strong ones. Rows: leader, front, middle, back, last.
const ITEM_ODDS := [
	{OIL: 35, DECOY: 20, BOUNCER: 20, SHIELD: 20, NITRO: 5},
	{BOUNCER: 25, OIL: 15, DECOY: 10, SHIELD: 15, NITRO: 20, SEEKER: 15},
	{SEEKER: 25, NITRO: 20, TRIPLE: 15, BOUNCER: 15, SHIELD: 10, SKYFALL: 10, STORM: 5},
	{TRIPLE: 28, SEEKER: 22, SKYFALL: 15, RAGE: 12, STORM: 8, NITRO: 10, SHIELD: 5},
	{RAGE: 30, TRIPLE: 25, STORM: 15, SKYFALL: 15, SEEKER: 15},
]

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
const SKY_R := 4.0                        # metres round a Skyfall that are hit (was 7: wider than half the road; owner 2026-12-26)
const COUNT_FROM := -3.6                 # seconds before GO the race clock starts at
const GP_POINTS := [10, 7, 5, 3, 2, 1]
const NAMES := ["Blaze", "Volt", "Mint", "Skye", "Plum", "Ash"]
const NET_LAG := 0.08                    # online: seconds a message is assumed to take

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
	var in_use := false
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
	var shield_t := 0.0
	var rage_t := 0.0
	var zap_t := 0.0
	var offroad := false
	var mud := false
	var wrong_t := 0.0
	var item := -1
	var item_n := 0
	var roul := 0.0
	# computer driver
	var lane := 0.0
	var lane_t := 0.0
	var use_t := 0.0
	var skill := 1.0
	# online: a kart another phone drives (see "online" below)
	var remote := false
	var gone := false       # its phone stopped sending
	var out := false       # Knockout: last at a checkpoint
	# a hidden shortcut (see "shortcuts" below)
	var br := -1            # the cut it drives on now, -1 = the road
	var bi := 0             # nearest sample of that cut
	var plan := -1          # computer driver: the cut it means to take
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

var track: Dictionary = {}
var karts: Array = []
var objs: Array = []       # things on the track: {id, kind, pos, y, ...}
var boxes: Array = []      # item boxes: {i, d, pos (Vector3), t (seconds until back)}
var events: Array = []
var t := COUNT_FROM        # race clock; 0 = GO
var laps := 3
var speed_class := 1
var time_trial := false
var done := false
var finish_count := 0
var rng := RandomNumberGenerator.new()
var _next_obj := 1
var _near := PackedByteArray()   # per sample: what is close (see _drive)
var _tick := 0
var net := false           # an online race: some karts are `remote`
var net_out: Array = []    # [event, payload] for the other phones; the game sends and empties it
## "race", "ko" (Knockout: at each checkpoint the last kart is out) or "coins" (Coin Rush: alone, grab coins until
## the clock runs out).
var rule := "race"
var ai_cuts := 0.0         # how often a computer driver takes a hidden shortcut it comes past
var ko_next := 0           # Knockout: checkpoints done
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

## opts: "mirror", "rule", "top" (m/s) and "skill" (a campaign cup sets its own), "cuts" (see ai_cuts).
## humans: how many karts people drive (0 = a demo race, 1, 2). solo = Time Trial (no rivals, no boxes).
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
	ai_cuts = float(opts.get("cuts", [0.0, 0.1, 0.35][speed_class]))
	ko_next = 0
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
	_next_obj = 1
	objs.clear()
	karts.clear()
	boxes.clear()
	_near = PackedByteArray()
	_near.resize(track.n)
	for z in track.mud:
		var zp := Tracks.at(track, z.i, z.d)
		z["pos"] = Vector2(zp.x, zp.z)
		_mark(int(z.i), 5, 1)
	for b in track.boosts:
		_mark(int(b.i) + 1, 3, 2)
	if not solo:
		for b in track.boxes:
			_mark(int(b.i), 3, 4)
	if not solo:
		for b in track.boxes:
			boxes.append({"i": b.i, "d": b.d, "pos": Tracks.at(track, b.i, b.d), "t": 0.0})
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
	if track.edge != "fall":
		for c in track.cuts:
			for j in range(int(c.span)):
				if j < 40 or j > int(c.span) - 40:
					_mark(int(c.i0) + j, 0, 8)
	else:
		for c in track.cuts:
			_mark(int(c.i0) + int(c.span) / 2, int(c.span) / 2, 8)
	if rule == "coins":
		_lay_coins()
	if solo:
		karts[0].item = TRIPLE
		karts[0].item_n = 3
	_rank()

## Coin Rush: the time a careful lap takes, and a little more.
func coin_secs(top: float) -> float:
	return clampf(ceilf(float(track.length) / (top * 0.74)), 30.0, 90.0)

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
	_karts_meet()
	_drafts(dt)
	_step_objs(dt)
	for b in boxes:
		if b.t > 0.0:
			b.t -= dt
	_tick += 1
	if _tick % 4 == 0:
		_rank()
	if rule == "ko" and not done:
		_knockout()
	if not done and net:
		# online: over when every person still here is in, or 25 s after this phone's own kart
		var all_in := true
		for k in karts:
			if k.human and not k.finished and not k.gone:
				all_in = false
		# (a Knockout ends with the judge's last verdict)
		if (all_in and rule != "ko") or (_own_finish >= 0.0 and t > _own_finish + 25.0):
			_end_race()
	elif not done:
		var all_in := true
		for k in karts:
			if k.human and not k.finished and not k.out:
				all_in = false
		if finish_count == karts.size() or (all_in and _humans() > 0):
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
	if k.boost_t > 0.0 or k.rage_t > 0.0 or k.spin_t > 0.0:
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
	k.hop_t = maxf(0.0, k.hop_t - dt)
	k.spin_t = maxf(0.0, k.spin_t - dt)
	k.flip_t = maxf(0.0, k.flip_t - dt)
	k.safe_t = maxf(0.0, k.safe_t - dt)
	k.shield_t = maxf(0.0, k.shield_t - dt)
	k.zap_t = maxf(0.0, k.zap_t - dt)
	k.boost_t = maxf(0.0, k.boost_t - dt)
	if k.roul > 0.0:
		k.roul -= dt
		if k.roul <= 0.0:
			_give_item(k)
	if k.fall_t > 0.0:
		k.fall_t -= dt
		if k.fall_t <= 0.0:
			_respawn(k)
		return
	var n: int = track.n
	var grip: float = track.grip
	var steer := clampf(k.in_steer, -1.0, 1.0)
	var gas := k.in_gas and k.stall_t <= 0.0
	var brake := k.in_brake
	var control := k.spin_t <= 0.0 and k.flip_t <= 0.0
	if k.rage_t > 0.0:
		k.rage_t -= dt
		# RAGE drives itself down the middle of the road, flat out
		var ahead := ahead_of(k, 7.0, 0.0)
		var want := (Vector2(ahead.x, ahead.z) - k.pos).angle()
		steer = clampf(wrapf(want - k.a, -PI, PI) * 4.0, -1.0, 1.0)
		gas = true
		brake = false
		control = true
		if k.rage_t <= 0.0:
			k.safe_t = 1.0
			events.append(["rage_end", k.id, 0])
	var maxv := k.top * k.speed_mul * k.skill
	var top := maxv
	if k.rage_t > 0.0:
		top *= 1.5
	elif k.boost_t > 0.0:
		top *= 1.0 + k.boost_k
	else:
		if k.offroad:
			top *= 0.5
		elif k.mud:
			top *= 0.6
	if k.zap_t > 0.0 and k.rage_t <= 0.0:
		top *= 0.7
	if k.drafting:
		top *= 1.04
	# drifting: starts with a hop while turning at speed; let go to fire the mini-turbo
	if control and k.rage_t <= 0.0:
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
	k.w = rate
	k.a = wrapf(k.a + rate * dt, -PI, PI)
	fwd = Vector2(cos(k.a), sin(k.a))
	var side := Vector2(-fwd.y, fwd.x)
	var f := k.vel.dot(fwd)
	var l := k.vel.dot(side)
	if control:
		if gas:
			if f < top:
				f = minf(top, f + ACCEL * (2.4 if (k.boost_t > 0.0 or k.rage_t > 0.0) else 1.0) * dt)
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
	l *= exp(-(DRIFT_GRIP if k.drift != 0 else GRIP) * grip * dt)
	k.vel = fwd * f + side * l
	k.f = f
	k.pos += k.vel * dt
	# where on the track
	var old_lap := lap_of(k)
	var near: int = 0       # bit 1 = mud close, 2 = a pad, 4 = a box row, 8 = a cut's mouth
	if k.br >= 0:
		if not _on_cut(k, dt):
			return
	else:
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
		k.y = Tracks.at(track, best + clampf(along, -1.0, 1.0), 0.0).y
		var half: float = track.half
		near = _near[best]
		k.offroad = absf(k.d) > half and track.edge == "grass"
		if near & 8 and absf(k.d) > half * 0.97 and k.rage_t <= 0.0 and _enter_cut(k):
			pass    # it slipped into a hidden shortcut
		elif track.edge == "fall" and track.walled[best] == 0:
			if absf(k.d) > half + 0.9 and k.rage_t <= 0.0:
				_fall(k)
				return
			if k.rage_t > 0.0:
				_clamp_side(k, sp, sdir, sright, half, rel)
		elif absf(k.d) > float(track.lims[best]) - NOSE - 0.8:      # (lims: tunnels and bridges are narrower than the open road)
			var room := float(track.lims[best])
			if not (near & 8) or not _by_mouth(k):
				room -= NOSE * absf(fwd.dot(sright))
			if absf(k.d) > room:
				_wall(k, sp, sdir, sright, room, rel, maxv, dt)
			elif absf(k.d) > room - 0.8 and fwd.dot(sright) * signf(k.d) > 0.3:
				_along(k, sdir, sright, dt)      # it bounced off a hand's breadth: still facing the wall, keep turning
	# pads, mud, boxes
	k.mud = false
	if near & 1:
		for z in track.mud:
			if (z.pos as Vector2).distance_to(k.pos) < float(z.r):
				k.mud = true
	if near & 2:
		for b in track.boosts:
			var off := _wrap_i(k.idx - int(b.i), n)
			if off >= 0 and off <= 3 and absf(k.d - float(b.d)) < 2.6:
				if k.boost_t < 0.5:
					events.append(["pad", k.id, 0])
				_boost(k, 0.9, 0.35)
	if near & 4:
		for b in boxes:
			if b.t <= 0.0:
				var bp: Vector3 = b.pos
				if Vector2(bp.x, bp.z).distance_to(k.pos) < 2.1 and absf(bp.y - k.y) < 3.0:
					b.t = 2.5
					events.append(["box", k.id, boxes.find(b)])
					if k.item < 0 and k.roul <= 0.0:
						k.roul = 1.5 if k.human else 1.0
	# using what you hold
	if k.in_use:
		k.in_use = false
		if k.item >= 0 and control and k.rage_t <= 0.0:
			_use_item(k)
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
	if new_lap > old_lap and not k.finished:
		if new_lap >= laps:
			_finish(k)
		else:
			events.append(["lap", k.id, new_lap + 1])

func _finish(k: Kart) -> void:
	k.finished = true
	k.finish_time = snappedf(t, 0.001)      # as it goes to the other phones: two in the same thousandth are level on every one
	finish_count += 1
	if k.human and _own_finish < 0.0:
		_own_finish = t
	events.append(["finish", k.id, finish_count])

func _fall(k: Kart) -> void:
	k.fall_t = 1.3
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

# ---------- hidden shortcuts (owner 2026-12-26) ----------
# A cut (Tracks.cut) is a narrow road of its own from one place of the lap to another. A kart that leaves the road
# where a cut begins (or ends) is "on" it: k.br / k.bi say where. Its place in the lap (idx, prog) runs on evenly from
# the one end to the other, so laps, places and items need not know.

## Which way the road runs under this kart.
func road_dir(k: Kart) -> Vector2:
	return track.cuts[k.br].dir[k.bi] if k.br >= 0 else track.dir[k.idx]

## A point `ahead` samples further on, d metres right of the middle, along the cut it is on (and out of its end).
func ahead_of(k: Kart, ahead: float, d: float) -> Vector3:
	if k.br < 0:
		return Tracks.at(track, k.idx + ahead, d)
	var c: Dictionary = track.cuts[k.br]
	var f := k.bi + ahead
	if f <= float(c.b):
		return Tracks.at_cut(c, f, clampf(d, -1.2, 1.2))
	return Tracks.at(track, int(c.i1) - (int(c.n) - 1 - int(c.b)) + (f - float(c.b)), float(c.s1) * float(track.half) * 0.5)

func _enter_cut(k: Kart) -> bool:
	for ci in track.cuts.size():
		var c: Dictionary = track.cuts[ci]
		var off := posmod(k.idx - int(c.i0), int(track.n))
		if off > int(c.span):
			continue
		var best := -1
		var best_d := INF
		# (without a shoulder the ground beside the road, before its middle has left it, is the shortcut's own)
		var more := 0 if track.edge == "grass" or absf(k.d) < float(track.half) else 14
		for j in range(maxi(0, int(c.a) - 2 - more), mini(int(c.n), int(c.b) + 3 + more)):
			var q: Vector3 = c.pos[clampi(j, 0, int(c.n) - 1)]
			var dd := Vector2(q.x, q.z).distance_squared_to(k.pos)
			if dd < best_d:
				best_d = dd
				best = clampi(j, 0, int(c.n) - 1)
		if best_d > (CUT_IN * CUT_IN) or int(c.m[best]) < 0:
			continue
		# running wide past its far end, on the shoulder and with the race, is not taking it
		if best > int(c.n) / 2 and track.edge == "grass" and absf(k.d) < float(track.limit) - 0.5 and k.vel.dot(track.dir[k.idx]) > 0.0:
			continue
		k.br = ci
		k.bi = best
		_cut_place(k, c)
		k.offroad = false
		events.append(["cut_in", k.id, ci])
		return true
	return false

const CUT_IN := 3.6    # metres from the middle of a cut that count as on it

## idx and prog for a kart on a cut.
func _cut_place(k: Kart, c: Dictionary) -> void:
	var u := float(k.bi) / (int(c.n) - 1)
	var to := posmod(int(c.i0) + int(round(u * int(c.span))), int(track.n))
	k.prog += _wrap_i(to - k.idx, int(track.n))
	k.idx = to
	k.along = 0.0

## Where a kart on a cut is now: nearest sample, metres off its middle, height.
func _cut_find(k: Kart, c: Dictionary) -> void:
	var best := k.bi
	var best_d := INF
	for j in range(maxi(0, k.bi - 3), mini(int(c.n), k.bi + 6)):
		var q: Vector3 = c.pos[j]
		var dd := Vector2(q.x, q.z).distance_squared_to(k.pos)
		if dd < best_d:
			best_d = dd
			best = j
	k.bi = best
	var sp: Vector3 = c.pos[best]
	var rel := k.pos - Vector2(sp.x, sp.z)
	k.d = rel.dot(c.right[best])
	k.y = Tracks.at_cut(c, best + clampf(rel.dot(c.dir[best]) / float(c.step), -1.0, 1.0), 0.0).y

## One step on a cut. False when the kart fell off it.
func _on_cut(k: Kart, dt: float) -> bool:
	var c: Dictionary = track.cuts[k.br]
	_cut_find(k, c)
	k.offroad = false
	var m: int = c.m[k.bi]
	var over := absf(k.d) > float(c.half)
	if m >= 0:
		# near a mouth: back on the road (or on its shoulder) means off the cut
		var i := _nearest(m, k.pos, 6, 7)
		var q: Vector3 = track.pos[i]
		var md := (k.pos - Vector2(q.x, q.z)).dot(track.right[i])
		var room: float = float(track.half) * 0.96
		if absf(md) <= room or (over and absf(md) <= float(track.limit)):
			var through := k.bi > int(c.n) / 2
			k.br = -1
			k.prog += _wrap_i(i - k.idx, int(track.n))
			k.idx = i
			k.d = md
			k.along = (k.pos - Vector2(q.x, q.z)).dot(track.dir[i]) / float(track.step)
			k.y = Tracks.at(track, i + clampf(k.along, -1.0, 1.0), 0.0).y
			k.offroad = absf(md) > float(track.half) and track.edge == "grass"
			events.append(["cut_out" if through else "cut_back", k.id, track.cuts.find(c)])
			return true
	_cut_place(k, c)
	if over:
		if track.edge == "fall" and k.rage_t <= 0.0:
			if absf(k.d) > float(c.half) + 0.7:
				_fall(k)
				return false
		else:
			var sp: Vector3 = c.pos[k.bi]
			_wall(k, sp, c.dir[k.bi], c.right[k.bi], float(c.half), k.pos - Vector2(sp.x, sp.z), k.top * k.speed_mul * k.skill, dt)
	if absi(k.bi - int(c.pad)) <= 1:
		if k.boost_t < 0.5:
			events.append(["pad", k.id, 0])
		_boost(k, 0.8, 0.3)
	return true

# ---------- Knockout ----------

## Samples from the start line to checkpoint i (0..): karts - 1 of them share the race evenly, the last is the finish.
func ko_at(i: int) -> float:
	return float(laps * int(track.n)) * (i + 1) / maxi(karts.size() - 1, 1)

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
		if list[i] is Array and list[i].size() >= 2 and int(list[i][0]) >= 0 and int(list[i][0]) < karts.size() and not karts[int(list[i][0])].out and ko_alive() >= 2:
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
	last.br = -1
	last.fall_t = 999.0     # nothing on the track sees it any more
	events.append(["knocked", last.id, alive])
	_rank()
	if alive == 2:
		for k in karts:
			if not k.out and not k.finished:
				k.finished = true
				k.finish_time = snappedf(at, 0.001)
				finish_count += 1
				events.append(["finish", k.id, 1])
		_end_race()

# ---------- Coin Rush ----------

## Coins all round the lap in lines that swing across the road, five in a heap here and there, a trail through every
## hidden shortcut.
func _lay_coins() -> void:
	var n: int = track.n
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
	for c in track.cuts:
		for j in range(int(c.a), int(c.b), 3):
			_coin(Tracks.at_cut(c, j, 0.0), posmod(int(c.i0) + int(round(float(j) / (int(c.n) - 1) * int(c.span))), n), 5 if j % 2 == 0 else 1)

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
func _wall(k: Kart, sp: Vector3, sdir: Vector2, sright: Vector2, room: float, rel: Vector2, maxv: float, dt: float) -> void:
	var s := signf(k.d)
	var hit := k.vel.dot(sright) * s
	_clamp_side(k, sp, sdir, sright, room, rel)
	if hit > 1.5 and absf(k.f) > 8.0:
		events.append(["wall", k.id, 0])
	if hit > 0.0:
		k.vel *= 1.0 - 0.5 * clampf(hit / 22.0, 0.0, 1.0)
	var slow := maxv * 0.5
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

## Is this kart where a shortcut opens in the barrier? (There it may stick its nose through.)
func _by_mouth(k: Kart) -> bool:
	for c in track.cuts:
		for j in int(c.n):
			if int(c.m[j]) < 0:
				continue
			var q: Vector3 = c.pos[j]
			if Vector2(q.x, q.z).distance_squared_to(k.pos) < 30.0:
				return true
	return false

## Laps finished so far (0 on the first lap).
func lap_of(k: Kart) -> int:
	return int(floor(k.prog / float(track.n))) if k.prog >= 0.0 else -1

func _respawn(k: Kart) -> void:
	var p: Vector3 = track.pos[k.idx] if k.br < 0 else track.cuts[k.br].pos[k.bi]
	k.pos = Vector2(p.x, p.z)
	k.y = p.y
	k.a = road_dir(k).angle()
	k.vel = Vector2.ZERO
	k.f = 0.0
	k.d = 0.0
	k.safe_t = 1.5
	events.append(["respawn", k.id, 0])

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
			if a.rage_t > 0.0 and b.rage_t <= 0.0:
				hit(b, "spin", a.id)
			elif b.rage_t > 0.0 and a.rage_t <= 0.0:
				hit(a, "spin", b.id)

## Slipstream: sit close behind another kart for a moment and you are pulled past it.
func _drafts(dt: float) -> void:
	for k in karts:
		if k.remote:
			continue
		k.drafting = false
		k.draft_of = -1
		if k.fall_t > 0.0 or k.f < k.top * 0.6 or k.boost_t > 0.0 or k.rage_t > 0.0:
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

## Something hits a kart. Returns true when it took effect (a shield, RAGE or the blink after a hit stop it).
func hit(k: Kart, kind: String, by: int) -> bool:
	if k.remote:
		return false   # its own phone decides (and tells us: net_hit)
	if k.rage_t > 0.0 or k.safe_t > 0.0 or k.fall_t > 0.0:
		return false
	if k.shield_t > 0.0:
		k.shield_t = 0.0
		k.safe_t = 0.6
		events.append(["shield_pop", k.id, by])
		if net:
			net_out.append(["hit", {"k": k.id, "kind": "shield_pop", "by": by}])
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

# ---------- items ----------

func _row_for(k: Kart) -> int:
	var n := karts.size()
	if n <= 1 or k.place == 1:
		return 0
	if k.place == n:
		return 4
	var r := float(k.place - 1) / float(n - 1)
	return 1 if r <= 0.34 else (2 if r <= 0.67 else 3)

## The box's pick for a kart in this place (public: the test checks the odds).
func roll_item(k: Kart) -> int:
	var odds: Dictionary = ITEM_ODDS[_row_for(k)]
	var total := 0
	for key in odds:
		total += int(odds[key])
	var pick := rng.randi_range(1, total)
	for key in odds:
		pick -= int(odds[key])
		if pick <= 0:
			return int(key)
	return NITRO

func _give_item(k: Kart) -> void:
	k.item = roll_item(k)
	k.item_n = 3 if k.item == TRIPLE else 1
	k.use_t = rng.randf_range(0.8, 3.5)
	events.append(["item", k.id, k.item])

## id >= 0: a thing another phone made (it keeps that phone's number for it).
func _spawn(kind: int, k: Kart, at: Vector2, id: int = -1) -> Dictionary:
	var o := {"id": id if id >= 0 else _next_obj, "kind": kind, "pos": at, "y": k.y, "owner": k.id, "t": 0.0, "idx": k.idx, "vel": Vector2.ZERO, "target": -1, "dead": false}
	if id < 0:
		_next_obj += 1
	objs.append(o)
	return o

func _use_item(k: Kart) -> void:
	var it := k.item
	k.item_n -= 1
	if k.item_n <= 0:
		k.item = -1
	var fwd := Vector2(cos(k.a), sin(k.a))
	events.append(["use", k.id, it])
	var made := {}
	var victims: Array = []
	match it:
		NITRO, TRIPLE:
			_boost(k, 1.6, 0.35)
		SHIELD:
			k.shield_t = 10.0
		RAGE:
			k.rage_t = 5.0 + 0.5 * maxi(0, k.place - 3)
			k.spin_t = 0.0
			k.flip_t = 0.0
			k.drift = 0
		STORM:
			for o in karts:
				if o.place < k.place and not o.finished:
					if o.remote:
						victims.append(o.id)
					elif hit(o, "spin", k.id):
						o.zap_t = 4.0
		OIL, DECOY:
			made = _spawn(it, k, k.pos - fwd * 3.0)
		BOUNCER:
			made = _spawn(it, k, k.pos + fwd * 2.6)
			made.vel = fwd * 46.0
			made["bounces"] = 0
		SEEKER:
			made = _spawn(it, k, k.pos + fwd * 2.6)
			made["pf"] = float(k.idx) + 1.5
			made["d"] = k.d
			for c in karts:
				if c.place == k.place - 1:
					made.target = c.id
		SKYFALL:
			made = _spawn(it, k, k.pos)
			for c in karts:
				if c.place == 1:
					made.target = c.id
	if net:
		var at: Vector2 = made.pos if not made.is_empty() else k.pos
		net_out.append(["use", {"k": k.id, "it": it, "id": int(made.id) if not made.is_empty() else -1,
			"x": snappedf(at.x, 0.01), "z": snappedf(at.y, 0.01), "a": snappedf(k.a, 0.001),
			"tg": int(made.target) if not made.is_empty() else -1, "v": victims}])

func _step_objs(dt: float) -> void:
	var n: int = track.n
	for o in objs:
		o.t += dt
		match int(o.kind):
			OIL, DECOY:
				if o.t > 90.0:
					o.dead = true
				for k in karts:
					if not k.remote and (k.id != o.owner or o.t > 0.6) and absf(k.y - float(o.y)) < 2.5 and k.pos.distance_to(o.pos) < 1.9 and k.fall_t <= 0.0:
						o.dead = true
						_net_gone(o)
						hit(k, "spin" if o.kind == OIL else "flip", o.owner)
						break
			BOUNCER:
				o.pos += o.vel * dt
				var best := int(o.idx)
				var best_d := INF
				for j in range(-4, 8):
					var i := posmod(int(o.idx) + j, n)
					var p: Vector3 = track.pos[i]
					var dd := Vector2(p.x, p.z).distance_squared_to(o.pos)
					if dd < best_d:
						best_d = dd
						best = i
				o.idx = best
				var sp: Vector3 = track.pos[best]
				var sr: Vector2 = track.right[best]
				var d := ((o.pos as Vector2) - Vector2(sp.x, sp.z)).dot(sr)
				o.y = sp.y
				var edge: float = float(track.half) if track.edge != "grass" else float(track.lims[best])
				if absf(d) > edge:
					if track.edge == "fall" and track.walled[best] == 0:
						o.dead = true
					else:
						var out: float = (o.vel as Vector2).dot(sr) * signf(d)
						if out > 0.0:
							o.vel -= sr * (signf(d) * out * 2.0)
							o.bounces += 1
							events.append(["bounce", -1, o.id])
				if o.t > 7.0 or int(o.bounces) > 5:
					o.dead = true
				_obj_hits(o, 2.0, "flip", 0.35)
			SEEKER:
				var tk: Kart = karts[o.target] if int(o.target) >= 0 else null
				if tk != null and (tk.finished or tk.fall_t > 0.0):
					tk = null
				if tk != null and (tk.pos.distance_to(o.pos) < 14.0 and absf(tk.y - float(o.y)) < 3.0):
					o.pos = (o.pos as Vector2).move_toward(tk.pos, 52.0 * dt)
					o.y = tk.y
				else:
					o.pf = float(o.pf) + 52.0 * dt / float(track.step)
					if tk != null:
						o.d = move_toward(float(o.d), tk.d, 9.0 * dt)
					var p := Tracks.at(track, float(o.pf), clampf(float(o.d), -float(track.half), float(track.half)))
					if tk != null and tk.br >= 0:    # its target took a shortcut: after it
						var c: Dictionary = track.cuts[tk.br]
						var into := fposmod(float(o.pf) - float(c.i0), float(n)) / float(c.span)
						if into <= 1.0:
							p = Tracks.at_cut(c, into * (int(c.n) - 1), 0.0)
					o.pos = Vector2(p.x, p.z)
					o.y = p.y
				if o.t > 7.0:
					o.dead = true
				_obj_hits(o, 2.2, "flip", 0.5)
			SKYFALL:
				var tk: Kart = karts[o.target] if int(o.target) >= 0 else null
				if tk == null or tk.id == o.owner:
					o.dead = true
					continue
				if o.t < 2.4:
					o.pos = tk.pos
					o.y = tk.y
				else:
					o.dead = true
					events.append(["blast", -1, [o.pos, o.y]])
					for k in karts:
						if not k.remote and k.id != o.owner and k.pos.distance_to(o.pos) < SKY_R and absf(k.y - float(o.y)) < 4.0:
							hit(k, "flip", o.owner)
	var keep: Array = []
	for o in objs:
		if o.dead:
			events.append(["gone", -1, o.id])
		else:
			keep.append(o)
	objs = keep

func _obj_hits(o: Dictionary, radius: float, kind: String, owner_safe: float) -> void:
	if o.dead:
		return
	for k in karts:
		if k.remote or (k.id == o.owner and o.t < owner_safe + (99.0 if int(o.kind) == SEEKER else 0.0)):
			continue
		if k.fall_t <= 0.0 and absf(k.y - float(o.y)) < 2.5 and k.pos.distance_to(o.pos) < radius:
			o.dead = true
			_net_gone(o)
			hit(k, kind, o.owner)
			return

# ---------- online ----------
# Each phone drives its own kart for real and tells the others where it is a few times a second
# (net_pack -> net_apply); in between they predict it from its speed and turn rate. The host's
# phone also drives the computer karts. Things thrown or dropped are made on every phone
# (net_use); whether one hits a kart is decided on that kart's own phone, which tells the rest
# (net_hit, net_gone). The game script carries the messages.

## Call after setup(): `owned` = ids of the karts this phone drives; the rest become `remote`.
func net_setup(owned: Array) -> void:
	net = true
	ko_judge = 0 in owned
	var low := 99
	for k in karts:
		k.remote = not (k.id in owned)
		k.n_pos = k.pos
		k.n_a = k.a
		if not k.remote:
			low = mini(low, k.id)
	_next_obj = (low + 1) * 100000 + 1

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
	var out := {"karts": [], "boxes": [], "got": [], "ko": ko_log.duplicate(true), "firsts": [], "shape": Tracks.VERSION}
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
	for b in boxes:
		out.boxes.append(b.t)
	for i in coins.size():
		if coins[i].got:
			out.got.append(i)
	return out

## Puts a race kept by snapshot() back (after the same setup()). False, and nothing changed, when it does not fit.
func restore(d: Dictionary) -> bool:
	if int(d.get("shape", 1)) != Tracks.VERSION:     # half a race on a lap of another length: it starts again
		return false
	if not d.get("karts") is Array or (d.karts as Array).size() != karts.size() or not d.get("boxes") is Array or (d.boxes as Array).size() != boxes.size():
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
		if k.br >= track.cuts.size():
			k.br = -1
	for f in d.get("firsts", []):
		check_first[int(f[0])] = float(f[1])
	if not d.has("firsts"):     # kept before there were checkpoints: they count as passed, in silence
		for k in karts:
			while k.check < laps * (track.checks.size() + 1) and k.prog >= _check_goal(k.check):
				k.check += 1
	ko_log = (d.get("ko", []) as Array).duplicate(true)
	for i in boxes.size():
		boxes[i].t = float(d.boxes[i])
	for i in d.get("got", []):
		if int(i) < coins.size():
			coins[int(i)].got = true
	_rank()
	return true

func _net_gone(o: Dictionary) -> void:
	if net:
		net_out.append(["gone", {"o": int(o.id)}])

## Where this phone's karts are now, for the others.
func net_pack() -> Array:
	var out: Array = []
	for k in karts:
		if k.remote:
			continue
		out.append([k.id, snappedf(k.pos.x, 0.01), snappedf(k.pos.y, 0.01), snappedf(k.a, 0.001),
			snappedf(k.vel.x, 0.01), snappedf(k.vel.y, 0.01), snappedf(k.w, 0.01), k.idx, snappedf(k.prog, 0.01),
			snappedf(k.in_steer, 0.01), k.drift, snappedf(k.charge, 0.01), snappedf(k.spin_t, 0.01), snappedf(k.flip_t, 0.01),
			snappedf(k.fall_t, 0.01), snappedf(k.shield_t, 0.01), snappedf(k.rage_t, 0.01), snappedf(k.boost_t, 0.01),
			snappedf(k.zap_t, 0.01), snappedf(k.safe_t, 0.01), 1 if k.finished else 0, snappedf(k.finish_time, 0.001), snappedf(k.hop_t, 0.01), k.br, k.bi])   # (the last two since pack v6)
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
		if absi(_wrap_i(int(raw[7]) - k.idx, int(track.n))) > 6:
			k.idx = posmod(int(raw[7]), int(track.n))
		k.prog = float(raw[8])
		k.in_steer = float(raw[9])
		k.drift = int(raw[10])
		k.charge = float(raw[11])
		k.spin_t = float(raw[12])
		k.flip_t = float(raw[13])
		k.fall_t = float(raw[14])
		k.shield_t = float(raw[15])
		k.rage_t = float(raw[16])
		k.boost_t = float(raw[17])
		k.zap_t = float(raw[18])
		k.safe_t = float(raw[19])
		k.hop_t = float(raw[22])
		k.br = -1
		if (raw as Array).size() >= 25 and int(raw[23]) >= 0 and int(raw[23]) < track.cuts.size():
			k.br = int(raw[23])
			k.bi = clampi(int(raw[24]), 0, int(track.cuts[k.br].n) - 1)
		if int(raw[20]) == 1 and not k.finished:
			k.finished = true
			k.finish_time = snappedf(float(raw[21]), 0.001)
			finish_count += 1
			events.append(["finish", k.id, finish_count])

## A kart another phone drives, between its messages: carried on by its last speed and turn
## rate, and eased towards that so a late message never makes it jump.
func _ghost(k: Kart, dt: float) -> void:
	k.n_age += dt
	for key in ["spin_t", "flip_t", "fall_t", "shield_t", "rage_t", "boost_t", "zap_t", "safe_t", "hop_t"]:
		k.set(key, maxf(0.0, float(k.get(key)) - dt))
	if k.n_age > 6.0 and not k.gone and t > 3.0:
		k.gone = true
		k.n_vel = Vector2.ZERO
		events.append(["left", k.id, 0])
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
	if k.br >= 0:
		_cut_find(k, track.cuts[k.br])   # (idx and prog came with the message)
		return
	var best := _nearest(k.idx, k.pos)
	k.idx = best
	var sp: Vector3 = track.pos[best]
	var rel := k.pos - Vector2(sp.x, sp.z)
	k.along = rel.dot(track.dir[best]) / float(track.step)
	k.d = rel.dot(track.right[best])
	k.y = Tracks.at(track, best + clampf(k.along, -1.0, 1.0), 0.0).y

## Another phone's kart used an item: the same thing appears here.
func net_use(p: Dictionary) -> void:
	var id := int(p.get("k", -1))
	if id < 0 or id >= karts.size() or not karts[id].remote:
		return
	var k: Kart = karts[id]
	var it := int(p.get("it", -1))
	var at := Vector2(float(p.get("x", k.pos.x)), float(p.get("z", k.pos.y)))
	var fwd := Vector2(cos(float(p.get("a", k.a))), sin(float(p.get("a", k.a))))
	var oid := int(p.get("id", -1))
	var target := int(p.get("tg", -1))
	if target >= karts.size():
		target = -1
	events.append(["use", k.id, it])
	match it:
		STORM:
			var v = p.get("v", [])
			if v is Array:
				for vid in v:
					if int(vid) >= 0 and int(vid) < karts.size() and hit(karts[int(vid)], "spin", k.id):
						karts[int(vid)].zap_t = 4.0
		OIL, DECOY:
			if oid >= 0:
				_spawn(it, k, at, oid)
		BOUNCER:
			if oid >= 0:
				var o := _spawn(it, k, at, oid)
				o.vel = fwd * 46.0
				o["bounces"] = 0
		SEEKER:
			if oid >= 0:
				var o := _spawn(it, k, at, oid)
				o["pf"] = float(k.idx) + 1.5
				o["d"] = k.d
				o.target = target
		SKYFALL:
			if oid >= 0:
				var o := _spawn(it, k, at, oid)
				o.target = target

## Another phone's kart was hit (or its shield took it): show it here.
func net_hit(p: Dictionary) -> void:
	var id := int(p.get("k", -1))
	if id < 0 or id >= karts.size() or not karts[id].remote:
		return
	var kind := str(p.get("kind", "spin"))
	if kind not in ["spin", "flip", "shield_pop"]:
		return
	var k: Kart = karts[id]
	match kind:
		"spin":
			k.spin_t = 1.0
		"flip":
			k.flip_t = 1.3
		_:
			k.shield_t = 0.0
	events.append([kind, k.id, int(p.get("by", -1))])

## A thing on the track hit a kart on another phone: it is gone here too.
func net_gone(id: int) -> void:
	for o in objs:
		if int(o.id) == id:
			o.dead = true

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
		return a.finish_time > b.finish_time or (a.finish_time == b.finish_time and a.id < b.id)    # Knockout: who lasted longer
	if a.finished != b.finished:
		return a.finished
	if a.finished:
		return a.finish_time < b.finish_time or (a.finish_time == b.finish_time and a.id < b.id)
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
	# a lane across the road: wanders, dodges what lies ahead, goes for boxes when empty-handed
	k.lane_t -= dt
	if k.lane_t <= 0.0:
		k.lane_t = rng.randf_range(2.5, 6.0)
		k.lane = rng.randf_range(-1.0, 1.0) * (half - 2.5)
	if (_tick + k.id) % 6 == 0:
		_pick_lane(k, n, half)
	_steer_ai(k, dt, n, half)

func _pick_lane(k: Kart, n: int, half: float) -> void:
	if k.br >= 0:
		return
	if k.item < 0 and k.roul <= 0.0:
		for b in boxes:
			var off := _wrap_i(int(b.i) - k.idx, n)
			if b.t <= 0.0 and off > 0 and off < 14 and absf(float(b.d) - k.d) < 5.0:
				k.lane = float(b.d)
				break
	for o in objs:
		if int(o.kind) == OIL or int(o.kind) == DECOY:
			var off := _wrap_i(int(o.idx) - k.idx, n)
			if off > 0 and off < 12:
				var sp: Vector3 = track.pos[int(o.idx)]
				var od := ((o.pos as Vector2) - Vector2(sp.x, sp.z)).dot(track.right[int(o.idx)])
				if absf(od - k.lane) < 3.0:
					k.lane = clampf(od + (4.0 if od < 0.0 else -4.0), -(half - 1.5), half - 1.5)

func _steer_ai(k: Kart, dt: float, n: int, half: float) -> void:
	var look := 3.0 + absf(k.f) * 0.2
	# a hidden shortcut ahead: the better the driver, the likelier it takes it
	if k.br < 0 and not track.cuts.is_empty():
		if k.plan < 0 and (_near[posmod(k.idx + 14, n)] & 8) != 0:
			var ci := Tracks.cut_after(track, k.idx, 14)
			if ci >= 0 and Tracks.cut_after(track, k.idx, 13) < 0 and rng.randf() < ai_cuts:
				k.plan = ci
		elif k.plan >= 0 and k.idx > int(track.cuts[k.plan].i0) + int(track.cuts[k.plan].a) + 12:
			k.plan = -1    # missed it
	elif k.br >= 0:
		k.plan = -1
	var tp := ahead_of(k, look, k.lane)
	if k.plan >= 0:
		var c: Dictionary = track.cuts[k.plan]
		var into := k.idx + look - int(c.i0)
		tp = Tracks.at_cut(c, into, 0.0) if into > 0.0 else Tracks.at(track, k.idx + look, float(c.s0) * half * 0.5)
	var want := (Vector2(tp.x, tp.z) - k.pos).angle()
	var diff := wrapf(want - k.a, -PI, PI)
	k.in_steer = clampf(diff * 3.0, -1.0, 1.0)
	# brake for the tightest bend in sight
	var maxc := 0.0
	var sum := 0.0
	for j in range(2, int(look * 2.2) + 2):
		var c: float = track.curv[posmod(k.idx + j, n)]
		if k.br >= 0:
			var cut: Dictionary = track.cuts[k.br]
			c = cut.curv[mini(k.bi + j, int(cut.n) - 1)]
		elif k.plan >= 0 and k.idx + j > int(track.cuts[k.plan].i0):
			c = track.cuts[k.plan].curv[mini(k.idx + j - int(track.cuts[k.plan].i0), int(track.cuts[k.plan].n) - 1)]
		maxc = maxf(maxc, absf(c))
		if j < 10:
			sum += c
	var safe := (1.5 * (0.55 + 0.45 * float(track.grip))) / maxf(maxc, 0.001)
	if k.drift != 0:
		safe *= 1.25
	k.in_gas = k.f < safe
	k.in_brake = k.f > safe * 1.2
	# drift through long bends (the better drivers; the limits went down by a fifth with the bigger tracks of 2026-12-27)
	var bend := sum / 8.0
	if k.br >= 0 or k.plan >= 0:
		k.in_drift = false
	elif k.drift == 0:
		k.in_drift = speed_class > 0 and absf(bend) > 0.019 and signf(bend) == signf(k.in_steer) and absf(k.in_steer) > 0.3 and absf(k.d) < half - 2.0
	else:
		var here: float = track.curv[posmod(k.idx + 3, n)]
		k.in_drift = absf(here) > 0.0095 and signf(here) == float(k.drift) and absf(k.d) < half - 1.0
	# items
	if k.item >= 0 and k.rage_t <= 0.0:
		k.use_t -= dt
		if k.use_t <= 0.0:
			if _wants_to_use(k, maxc):
				k.in_use = true
			k.use_t = 0.5

func _wants_to_use(k: Kart, maxc: float) -> bool:
	var fwd := Vector2(cos(k.a), sin(k.a))
	match k.item:
		NITRO, TRIPLE:
			return maxc < 0.02 and not k.offroad
		BOUNCER:
			for o in karts:
				if o != k:
					var rel: Vector2 = o.pos - k.pos
					if rel.dot(fwd) > 4.0 and rel.dot(fwd) < 30.0 and absf(rel.dot(Vector2(-fwd.y, fwd.x))) < 3.0:
						return true
			return rng.randf() < 0.05
		OIL, DECOY:
			for o in karts:
				if o != k:
					var rel: Vector2 = o.pos - k.pos
					if rel.dot(fwd) < -3.0 and rel.dot(fwd) > -25.0:
						return true
			return rng.randf() < 0.1
	return true

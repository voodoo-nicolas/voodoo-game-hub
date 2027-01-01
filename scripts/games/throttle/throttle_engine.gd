extends RefCounted

## Throttle: the race itself, pure logic (no nodes, runs headless). throttle_world.gd shows it.
##
## What makes it a dirt-bike race and not a kart race:
##  - a bike has a real height and a vertical speed: it leaves the ground when the ground falls away faster than gravity
##    pulls it down, flies, and lands. Every jump on a course is just its shape (throttle_tracks.gd), nothing is scripted.
##  - the rider leans: back at the lip = higher, forward = lower and quicker ("scrub"). In the air leaning turns the bike's
##    nose; land with the wheels along the ground = clean, nose first or on the back wheel's far side = crash.
##  - tricks in the air fill the nitro, but have to be finished before the ground comes.
##  - a long steep way down runs away with the bike: over the safe speed it starts to shake, and whoever does not brake is
##    thrown off. A steep way up lifts the front wheel unless the rider leans forward. Streams carry you sideways, rocks
##    shake bike and rider ("run", "climb", "flow", "rattle" in throttle_tracks.gd).
##  - the ground is mud, sand, water, ice, gravel...: each has its own grip and top speed; bends have banks to lean on.
##
## Units: metres, seconds. pos = Vector2(x, z); forward = (cos a, sin a); a growing turns right; pitch + = nose up.

const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")

const COUNT_FROM := -3.6
const TOPS := [22.5, 26.0, 29.5]        # top speed by class: Easy, Normal, Hard
const AI_SKILL := [0.86, 0.94, 1.0]
const NAMES := ["You", "Dusty", "Ridge", "Moxie", "Flint", "Juno"]
const GP_POINTS := [10, 7, 5, 3, 2, 1]
const G := 14.5
const LIP_MAX := 13.5                  # m/s upwards off a lip; what goes beyond counts only a third
const G_AIR := 12.0                    # once it flies it hangs a little longer: time for a trick
const ACC := 13.0
const BRAKE := 24.0
const LAT := 27.0                       # sideways hold on good dirt, m/s2: how tight a bend can be taken at a speed
const TURN := 2.7                       # rad/s when slow
const R := 0.8                          # a bike's size for bumps
const REV_YELLOW := 0.62                # the start: hold the needle in the yellow until the gate drops
const REV_RED := 0.84
const AIR_MIN := 0.32                   # shorter hops than this are not a jump
const BOOST_USE := 0.36                 # nitro a second
const BOOST_TOP := 1.2
const CRASH_T := 1.75
const LATE_T := 45.0                    # seconds the other people get once the first of them is home

enum {NO_HANDS, HEEL_CLICK, SUPERSEAT, WHIP, BACKFLIP, FRONTFLIP, CAN_CAN, FEET_UP, HANDSTAND, TAILWHIP, ROLL, SPIN, DOUBLE}
## name, seconds, points (new ones go at the end: online the number is sent)
const TRICKS := [["No-Hander", 0.62, 100], ["Heel Clicker", 0.68, 130], ["Flying Seat", 0.78, 180], ["Whip", 0.66, 150], ["Backflip", 0.95, 300], ["Frontflip", 1.02, 380],
	["Can-Can", 0.58, 110], ["Look, No Feet", 0.74, 170], ["Handstand", 1.0, 280], ["Tailwhip", 0.9, 330], ["Barrel Roll", 1.02, 360], ["Full Spin", 0.98, 340], ["Double Backflip", 1.55, 800]]
## With the stick in the middle: the next of these that there is time for.
const PLAIN := [CAN_CAN, HANDSTAND, NO_HANDS, SUPERSEAT, HEEL_CLICK, FEET_UP]
## Pressing again early in one of these makes it a bigger one.
const MORE := {BACKFLIP: DOUBLE, WHIP: SPIN}
const TURNS := {WHIP: 0.0, BACKFLIP: 1.0, FRONTFLIP: 1.0, TAILWHIP: 1.0, ROLL: 1.0, SPIN: 1.0, DOUBLE: 2.0}      # times round

class Bike:
	var id := 0
	var human := false
	var pos := Vector2.ZERO
	var y := 0.0
	var vy := 0.0
	var a := 0.0
	var vel := Vector2.ZERO
	var f := 0.0                 # speed along the bike
	var s := 0.0                 # place along the lap, samples (0..n)
	var idx := 0
	var d := 0.0                 # metres right of the middle
	var check_t := 0.0           # when it passed the last checkpoint
	var again_t := 0.0           # practice on a one-way course: seconds until it is back at the gate
	var lap := -1                # laps finished; -1 = has not reached the line yet
	var prog := 0.0              # lap * n + s
	var place := 1
	var top := 26.0
	var grade := 0.0             # slope of the ground along the bike
	# what the rider does
	var in_steer := 0.0
	var in_lean := 0.0           # -1 = back (pull up), 1 = forward
	var in_gas := false
	var in_brake := false
	var in_trick := false        # held on the ground = slide; pressed in the air = a trick
	var in_boost := false
	var trick_edge := false
	# in the air
	var air := false
	var air_t := 0.0
	var air_top := 0.0           # highest above where it left
	var lip_y := 0.0
	var pitch := 0.0
	var trick := -1
	var trick_t := 0.0
	var trick_dir := 1.0
	var done_tricks: Array = []  # finished in this jump
	var last_neutral := -1
	var wobble := 0.0            # 0..1: too fast downhill, the bars shake; at 1 the rider is thrown
	var rattle := 0.0            # 0..1: rocks under the wheels right now
	var loop_t := 0.0            # leaning back on a climb with the gas open: over it goes
	var drift := 0.0             # metres a second the water is carrying it (+ = right)
	var assist := true
	# on the ground
	var surf := 0
	var rough := false           # beside the trail
	var slide := 0.0             # 0..1 how far the back wheel hangs out
	var slide_dir := 1.0
	var slide_t := 0.0
	var wheelie := 0.0           # 0..1
	var wheelie_t := 0.0
	var squat := 0.0             # suspension pressed in, metres (0..0.35)
	var boost := 0.35            # the nitro left, 0..1
	var boosting := false
	var kick_t := 0.0            # a short shove (rocket start, clean landing)
	var crash_t := 0.0
	var crash_kind := ""
	var safe_t := 0.0
	var back_t := 0.0              # just put back on the trail after a crash: the view shows it (a race taken up again does not)
	var stun_t := 0.0
	var wrong_t := 0.0
	var wet_t := 0.0             # splashing
	# the start
	var rev := 0.0
	var cooked := false
	var stall_t := 0.0
	# the race
	var check := 0
	var lap_t0 := 0.0
	var laps_done: Array = []    # seconds of each lap
	var best_lap := 0.0
	var finished := false
	var finish_time := 0.0
	var out := false             # knocked out
	var tricks_n := 0
	var trick_pts := 0
	var crashes := 0
	var best_air := 0.0
	# the computer's rider
	var skill := 1.0
	var off := 0.0               # keeps this far from the line everybody wants
	var off_to := 0.0
	var off_t := 0.0
	var nerve := 0.5             # how readily it tries tricks
	var stuck_t := 0.0
	var start_at := 0.0
	# online
	var remote := false
	var gone := false
	var n_pos := Vector2.ZERO
	var n_vel := Vector2.ZERO
	var n_y := 0.0
	var n_age := 0.0

	func fwd() -> Vector2:
		return Vector2(cos(a), sin(a))

	## How far round a flip, a roll or a spin is (radians, never negative).
	func turned() -> float:
		if trick < 0 or not TURNS.has(trick):
			return 0.0
		var u := clampf(trick_t / float(TRICKS[trick][1]), 0.0, 1.0)
		if trick == WHIP:            # out and back
			return 1.15 * smoothstep(0.0, 0.75, sin(PI * u))
		return TAU * float(TURNS[trick]) * (u * u * (3.0 - 2.0 * u))

var track: Dictionary
var bikes: Array = []
var t := COUNT_FROM
var laps := 3
var rule := "race"            # race / ko (the last over the line each lap is out) / free (practice: no end)
var speed_class := 1
var events: Array = []
var done := false
var finish_count := 0
var out_count := 0
var first_home_t := -1.0
var human_done_t := -1.0
var holeshot := -1
var rng := RandomNumberGenerator.new()
var line := PackedFloat32Array()        # where the computer wants to be, metres right of the middle
var vmax := PackedFloat32Array()        # how quick it dares to be there
var first_at := {}                      # checkpoint number -> when the first one came through
# online
var net := false
var owned: Array = []
var net_out: Array = []
var ko_judge := true

func setup(track_i: int, humans: int, p_class: int, solo: bool, n_bikes: int = 6, seed_: int = -1, opts: Dictionary = {}) -> void:
	track = Tracks.build(track_i, bool(opts.get("mirror", false)))
	speed_class = clampi(p_class, 0, 2)
	rule = str(opts.get("rule", "race"))
	laps = int(opts.get("laps", track.laps))
	if seed_ < 0:
		rng.randomize()
	else:
		rng.seed = seed_
	var n_ := maxi(humans, 1) if solo else n_bikes
	if rule == "ko":
		laps = 1 if track.way else n_ - 1
	var top: float = opts.get("top", TOPS[speed_class])
	var skill: float = opts.get("skill", AI_SKILL[speed_class])
	_plan(top)
	bikes.clear()
	for i in n_:
		var b := Bike.new()
		b.id = i
		b.human = i < humans
		b.top = top
		b.skill = clampf(skill + rng.randf_range(-0.05, 0.03), 0.6, 1.02) if not b.human else 1.0
		b.nerve = rng.randf_range(0.25, 0.85)
		b.start_at = rng.randf_range(0.0, 0.32) * (1.4 - skill)
		b.off_to = rng.randf_range(-1.4, 1.4)
		b.assist = bool(opts.get("assist", true)) or not b.human
		bikes.append(b)
	# one line across the gate; the player somewhere in the middle
	var order: Array = range(n_)
	if n_ == 6:
		order = [2, 3, 1, 4, 0, 5]      # which slot each bike takes
	for i in n_:
		var b: Bike = bikes[i]
		var room: float = float(track.hw[posmod(-7, int(track.n))]) * 2.0 - 2.4
		var lane := 0.0 if n_ == 1 else lerpf(-room / 2.0, room / 2.0, float(order[i]) / (n_ - 1))
		_put(b, -7.0, lane)
		b.lap = -1
		b.prog = -7.0
	t = COUNT_FROM
	_rank()

func bike(id: int) -> Bike:
	return bikes[id]

## The computer's plan of the course: the line through the bends, and a speed for every metre of it.
func _plan(top: float) -> void:
	var n: int = track.n
	line.resize(n)
	vmax.resize(n)
	for i in n:
		var c: float = track.curv[i]
		line[i] = signf(c) * clampf(absf(c) * 34.0, 0.0, 1.0) * float(track.hw[i]) * 0.5
	for pass_i in 6:
		_soften(line, 8)
	for i in n:                    # round the mud, the deep sand and the ice where there is room
		for look in [0, 8, 16]:
			var j := (i + int(look)) % n
			if track.kind[j] in [Tracks.MUD, Tracks.SAND, Tracks.ICE] and line[i] > track.from[j] - 0.9 and line[i] < track.to[j] + 0.9:
				var left: float = track.from[j] + track.hw[j]
				var right: float = track.hw[j] - track.to[j]
				if maxf(left, right) > 2.0:
					line[i] = track.from[j] - minf(left * 0.5, 1.6) if left > right else track.to[j] + minf(right * 0.5, 1.6)
	for pass_i in 3:
		_soften(line, 5)
	for i in n:
		var c := absf(track.curv[i])
		var hold := LAT * 0.94 * (1.0 + 0.22 * clampf(absf(track.berm[i]), 0.0, 1.0)) * float(Tracks.SURF[Tracks.surface(track, i, line[i])].grip)
		vmax[i] = minf(top * 1.3, sqrt(hold / maxf(c, 0.004)))
		if track.run[i] > 0.0:      # down a long steep way they hold it back
			vmax[i] = minf(vmax[i], top * Tracks.safe_share(track.run[i]) * 1.0)
	for pass_i in 2:                # it has to be slow enough before the bend, not in it
		for k in range(n - 1, -1, -1):
			var after := vmax[(k + 1) % n]
			vmax[k] = minf(vmax[k], sqrt(after * after + 2.0 * 11.0 * float(track.step)))

func _soften(p: PackedFloat32Array, r: int) -> void:
	var n := p.size()
	var q := p.duplicate()
	for i in n:
		p[i] = (q[(i - r + n) % n] + q[i] * 2.0 + q[(i + r) % n]) / 4.0

func _put(b: Bike, s: float, d: float) -> void:
	var n: int = track.n
	b.s = fposmod(s, float(n))
	b.idx = int(b.s) % n
	b.d = d
	var p := Tracks.at(track, b.s, d)
	b.pos = Vector2(p.x, p.z)
	b.y = p.y
	b.vy = 0.0
	b.a = (track.dir[b.idx] as Vector2).angle()
	b.vel = Vector2.ZERO
	b.f = 0.0
	b.air = false
	b.air_t = 0.0
	b.trick = -1
	b.done_tricks.clear()
	b.grade = _grade(b)
	b.pitch = atan(b.grade)

# ---------- a step ----------

func step(dt: float) -> void:
	var was := t
	t += dt
	for sec in 3:
		if was < sec - 3.0 and t >= sec - 3.0:
			events.append(["count", -1, 3 - sec])
	for b in bikes:
		if t < 0.0:
			_grid(b, dt)
		elif was < 0.0:
			_launch(b)
	if was < 0.0 and t >= 0.0:
		events.append(["go", -1, 0])
	if t < 0.0:
		return
	for b in bikes:
		if b.out or b.gone:
			continue
		if b.remote:
			_remote(b, dt)
			continue
		if b.again_t > 0.0:            # over the finish in practice: it rolls out, then stands at the gate again
			b.again_t -= dt
			if b.again_t <= 0.0:
				_put(b, float(track.n) - 7.0, 0.0)      # still the same lap: the count goes on over the gate
				b.crash_t = 0.0
				b.lap_t0 = t
				b.boost = maxf(b.boost, 0.35)
				events.append(["again", b.id, 0])
		if not b.human or b.finished or b.again_t > 0.0:
			_think(b, dt)
		_ride(b, dt)
		_where(b, dt)
	_bumps()
	_judge()
	_rank()
	if rule != "free":
		_ending(dt)

## On the grid the throttle turns the needle: hold it in the yellow until the gate drops.
func _grid(b: Bike, dt: float) -> void:
	if b.remote:
		return
	if not b.human:
		b.in_gas = fposmod(t * 2.0 + b.id * 0.37, 1.0) < 0.5
		b.rev = lerpf(b.rev, 0.7 if b.in_gas else 0.3, dt * 5.0)
		return
	b.rev = clampf(b.rev + (dt * 0.92 if b.in_gas else -dt * 0.7), 0.0, 1.0)
	if b.rev > REV_RED and not b.cooked:
		b.cooked = true
		events.append(["redline", b.id, 0])
	elif b.rev < REV_YELLOW * 0.6:
		b.cooked = false            # let it sink right down and you may try again

func _launch(b: Bike) -> void:
	if b.remote:
		return
	b.lap_t0 = 0.0
	if not b.human:
		b.stall_t = b.start_at
		return
	if b.cooked:
		b.stall_t = 0.85
		events.append(["spin_start", b.id, 0])
	elif b.rev >= REV_YELLOW:
		b.kick_t = 0.9
		events.append(["rocket", b.id, 0])
	b.cooked = false

func _grade(b: Bike) -> float:
	var td: Vector2 = track.dir[b.idx]
	var fw := b.fwd()
	var ds := td.dot(fw)
	var dd := (track.right[b.idx] as Vector2).dot(fw)
	var st: float = track.step
	return (Tracks.ground(track, b.s + ds * 0.75 / st, b.d + dd * 0.75) - Tracks.ground(track, b.s - ds * 0.75 / st, b.d - dd * 0.75)) / 1.5

func _ride(b: Bike, dt: float) -> void:
	b.safe_t = maxf(0.0, b.safe_t - dt)
	b.back_t = maxf(0.0, b.back_t - dt)
	b.kick_t = maxf(0.0, b.kick_t - dt)
	b.stall_t = maxf(0.0, b.stall_t - dt)
	b.stun_t = maxf(0.0, b.stun_t - dt)
	b.squat = lerpf(b.squat, 0.0, 1.0 - exp(-7.0 * dt))
	if b.crash_t > 0.0:
		b.wobble = 0.0
		b.rattle = 0.0
		b.drift = 0.0
		_tumble(b, dt)
		return
	var fw := b.fwd()
	var side := Vector2(-fw.y, fw.x)
	b.f = b.vel.dot(fw)
	var lat := b.vel.dot(side)
	var edge := b.in_trick and not b.trick_edge
	b.trick_edge = b.in_trick
	b.boosting = b.in_boost and b.boost > 0.0 and b.stall_t <= 0.0 and not b.finished
	if b.boosting:
		b.boost = maxf(0.0, b.boost - BOOST_USE * dt)
		if b.boost <= 0.0:
			b.boosting = false
	if b.air:
		_fly(b, dt, edge)
		# a rider in the air can turn the bike, hardly its path
		b.a += b.in_steer * 0.75 * dt
		var sp := b.vel.length()
		if sp > 1.0:
			var want := b.vel.angle() + clampf(wrapf(b.a - b.vel.angle(), -PI, PI), -0.5, 0.5) * 0.55 * dt
			b.vel = Vector2.from_angle(want) * (sp + (3.5 * dt if b.boosting else 0.0))
	else:
		_drive(b, dt, fw, side, lat)
	# ---- move, then see where the ground is
	b.pos += b.vel * dt
	_locate(b)
	var g := Tracks.ground(track, b.s, b.d)
	var fall := b.vy - (G_AIR if b.air else G) * dt
	var y_free := b.y + (b.vy + fall) * 0.5 * dt
	if b.air:
		b.air_t += dt
		if y_free <= g:
			b.vy = fall
			_land(b, g)
		else:
			b.y = y_free
			b.vy = fall
			b.air_top = maxf(b.air_top, b.y - b.lip_y)
	else:
		if y_free > g + 0.02:
			b.air = true
			b.air_t = 0.0
			b.air_top = 0.0
			b.lip_y = b.y
			b.done_tricks.clear()
			# leaning back at the lip pops the bike up, forward keeps it low and quick
			if fall > 1.5:
				fall *= 1.0 - 0.17 * b.in_lean
			if fall > LIP_MAX:              # flat out with nitro at Hard: still meant to come down on the landing
				fall = LIP_MAX + (fall - LIP_MAX) * 0.3
			b.y = maxf(y_free, g)
			b.vy = fall
		else:
			var old := b.y
			b.y = g
			# the climb it carries into the next moment: the slope just behind, so the lip still counts
			var td: Vector2 = track.dir[b.idx]
			var v := b.vel
			var sp := v.length()
			if sp > 0.5:
				var u := v / sp
				var back := Tracks.ground(track, b.s - td.dot(u) * 1.1 / float(track.step), b.d - (track.right[b.idx] as Vector2).dot(u) * 1.1)
				b.vy = (g - back) / 1.1 * sp
			else:
				b.vy = 0.0
			b.squat = clampf(b.squat + maxf(0.0, (g - old) / maxf(dt, 0.001) - b.vy) * 0.002, 0.0, 0.32)
	_edges(b)

func _drive(b: Bike, dt: float, fw: Vector2, side: Vector2, lat: float) -> void:
	var was_surf := b.surf
	b.surf = Tracks.surface(track, b.idx, b.d)
	b.rough = absf(b.d) > float(track.hw[b.idx]) + 0.6
	b.grade = _grade(b)
	if b.surf in [Tracks.LAVA, Tracks.GORGE]:
		_crash(b, "lava" if b.surf == Tracks.LAVA else "gorge")
		return
	if b.surf == Tracks.WATER and was_surf != Tracks.WATER and b.f > 5.0:
		events.append(["splash", b.id, b.f])
	b.wet_t = 0.6 if b.surf == Tracks.WATER else maxf(0.0, b.wet_t - dt)
	var s: Dictionary = Tracks.SURF[b.surf]
	var grip := float(s.grip) * (0.6 if b.stun_t > 0.0 else 1.0)
	var banked := 0.0
	if track.berm[b.idx] != 0.0:        # up on the bank of a bend the wheels have something to push against
		banked = clampf(b.d * signf(track.berm[b.idx]) / float(track.hw[b.idx]), 0.0, 1.0) * clampf(absf(track.berm[b.idx]), 0.0, 1.0)
	grip *= 1.0 + 0.42 * banked
	# ---- speed
	var top := b.top * float(s.top)
	if b.boosting or b.kick_t > 0.0:
		top = b.top * maxf(float(s.top), 0.86) * BOOST_TOP
	var slope := b.grade                         # the face of a jump takes less out of it than a hill: it is short, and the run-up counts
	if track.lift[b.idx] > 0.0 and slope > 0.0:
		slope *= 0.35
	top *= 1.0 - 0.55 * clampf(slope, -0.18, 0.5)
	# along the trail: which way is it steep here, for this bike?
	var ahead := (track.dir[b.idx] as Vector2).dot(fw)
	var run: float = track.run[b.idx] if ahead > 0.3 and not b.rough else 0.0
	var climb: float = track.climb[b.idx] if ahead > 0.3 else 0.0
	var fore := b.in_lean > 0.25                 # weight over the front wheel
	top *= (1.0 + 0.3 * run) * (1.0 - (0.10 if fore else 0.3) * climb)
	if not b.human:
		top *= _band(b)
	var gas := b.in_gas and b.stall_t <= 0.0
	if b.in_brake:
		b.f = move_toward(b.f, -4.5, (BRAKE * clampf(float(s.grip) + 0.15, 0.3, 1.0) if b.f > 0.0 else 6.0) * dt)
	elif gas:
		if b.f < top:
			var pull := ACC * (1.9 if b.boosting or b.kick_t > 0.0 else 1.0) * (0.55 + 0.45 * float(s.grip))
			pull *= 1.0 if climb <= 0.0 or fore else 1.0 - 0.3 * climb
			b.f += pull * maxf(0.06, 1.0 - pow(maxf(b.f, 0.0) / top, 2.4)) * dt
		else:
			b.f = move_toward(b.f, top, 6.5 * float(s.drag) * dt)
	else:
		b.f = move_toward(b.f, 0.0, 3.2 * float(s.drag) * dt)
		if b.f > top:
			b.f = move_toward(b.f, top, 6.5 * float(s.drag) * dt)
	b.f -= G * (0.36 + 0.55 * run) * clampf(slope, -0.45, 0.45) * dt * (1.0 if absf(b.f) > 1.0 or gas else 0.0)
	# ---- too fast down a long slope: it starts to shake, more and more. Braking stops it, leaning back helps
	var want_rattle: float = float(track.rattle[b.idx]) * clampf(b.f / 14.0, 0.0, 1.15) * (0.6 if b.in_lean < -0.25 else 1.0) if not b.rough else 0.3 * clampf(b.f / 14.0, 0.0, 1.0)
	b.rattle = move_toward(b.rattle, want_rattle, dt * 6.0)
	var over := b.f / (b.top * Tracks.safe_share(run) * (1.09 if b.in_lean < -0.25 else 1.0)) - 1.0 if run > 0.0 else -1.0
	if over > 0.03 and not b.finished:
		b.wobble += (0.14 + over * 1.75) * (1.3 if b.rattle > 0.4 else 1.0) * (0.35 if b.in_brake else 1.0) * [0.6, 1.0, 1.15][clampi(speed_class, 0, 2)] * dt
	elif b.rattle > 0.5 and b.f > b.top * 0.92:            # flat out over the rocks: it shakes hard, but never throws you alone
		b.wobble = move_toward(b.wobble, 0.72, dt * 0.55)
	else:
		b.wobble = maxf(0.0, b.wobble - dt * (1.7 if b.in_brake else 0.85))
	if b.wobble >= 1.0:
		_crash(b, "wobble")
		return
	b.f -= 1.8 * b.rattle * dt
	b.a += (sin(t * 23.0 + b.id * 2.0) * b.wobble * b.wobble * 1.15 + (sin(t * 17.3 + b.id) + sin(t * 29.0 + b.id * 1.7)) * b.rattle * 0.26) * dt
	# ---- the water of a stream takes the bike along: steer against it
	b.drift = move_toward(b.drift, float(track.flow[b.idx]), dt * 9.0)
	b.pos += (track.right[b.idx] as Vector2) * b.drift * dt
	# ---- the slide: the back wheel hangs out, the bike comes round quicker and loses a little speed
	var want_slide: bool = b.in_trick and absf(b.in_steer) > 0.25 and b.f > 9.0
	if want_slide and b.slide < 0.1:
		b.slide_dir = signf(b.in_steer)
		b.slide_t = 0.0
	b.slide = move_toward(b.slide, 1.0 if want_slide else 0.0, dt * (5.0 if want_slide else 3.5))
	if b.slide > 0.5:
		b.slide_t += dt
		b.f -= 2.6 * dt
		_fill(b, 0.05 * dt)
	# ---- turning
	var v := absf(b.f)
	var rate := minf(TURN, LAT * grip * (1.0 + 0.45 * b.slide) / maxf(v, 1.0)) * clampf(v / 4.0, 0.0, 1.0) * signf(b.f)
	b.a += b.in_steer * rate * dt * (1.0 - 0.3 * b.wheelie)
	var hold := (9.0 if b.slide < 0.05 else lerpf(9.0, 4.2, b.slide)) * (grip * grip if grip < 0.6 else grip)
	lat *= exp(-hold * dt)
	fw = b.fwd()
	side = Vector2(-fw.y, fw.x)
	b.vel = fw * b.f + side * lat
	# ---- the front wheel: up with the throttle when leaning back
	var up := b.in_lean < -0.55 and gas and b.f > 5.0 and b.stall_t <= 0.0
	var rise := 1.0 if up else (climb * 0.55 if gas and not fore and b.f > 4.0 else 0.0)      # uphill it comes up by itself
	b.wheelie = move_toward(b.wheelie, rise, dt * (2.4 if rise > b.wheelie else 4.0))
	b.loop_t = b.loop_t + dt * climb if up and climb > 0.2 else maxf(0.0, b.loop_t - dt * 2.0)
	if b.loop_t > 0.85:                          # leaning back on a steep climb with the gas open
		b.loop_t = 0.0
		_crash(b, "back")
		return
	if b.wheelie > 0.6:
		b.wheelie_t += dt
		_fill(b, 0.045 * dt)
	else:
		b.wheelie_t = 0.0
	var lie := atan(b.grade) + b.wheelie * 0.62
	b.pitch = lerp_angle(b.pitch, lie, 1.0 - exp(-16.0 * dt))

func _fly(b: Bike, dt: float, edge: bool) -> void:
	b.slide = move_toward(b.slide, 0.0, dt * 4.0)
	b.wheelie = move_toward(b.wheelie, 0.0, dt * 3.0)
	if b.trick >= 0:
		b.trick_t += dt
		if b.trick_t >= float(TRICKS[b.trick][1]):
			b.done_tricks.append(b.trick)
			b.trick = -1
		elif edge and MORE.has(b.trick) and b.trick_t < 0.6 * float(TRICKS[b.trick][1]):
			_more(b, int(MORE[b.trick]))
	elif edge and b.air_t > 0.06:
		_start_trick(b, _which(b))
	# the nose: the rider's lean turns it; with balance help it follows the flight by itself
	var fly := atan2(b.vy, maxf(b.vel.length(), 4.0))
	if absf(b.in_lean) > 0.2 and b.trick < 0:
		b.pitch -= b.in_lean * 2.5 * dt
	elif b.assist:
		b.pitch = move_toward(b.pitch, fly, 1.7 * dt)
	else:
		b.pitch -= 0.22 * dt
	b.pitch = clampf(b.pitch, -1.5, 1.6)

func _which(b: Bike) -> int:
	var side := absf(b.in_steer) > 0.4
	if b.in_lean < -0.4:
		return ROLL if side else BACKFLIP
	if b.in_lean > 0.4:
		return TAILWHIP if side else FRONTFLIP
	if side:
		return WHIP
	var left := time_to_ground(b)
	for k in PLAIN.size():              # the next one there is time for; none: the quickest
		b.last_neutral = (b.last_neutral + 1) % PLAIN.size()
		if float(TRICKS[PLAIN[b.last_neutral]][1]) < left * 0.9:
			return PLAIN[b.last_neutral]
	return CAN_CAN

## A flip becomes a double, a whip a full spin: it goes on from where it is, never with a jerk.
func _more(b: Bike, which: int) -> void:
	var was := b.turned()
	b.trick = which
	b.trick_t = 0.0
	while b.turned() < was and b.trick_t < 1.0:
		b.trick_t += 0.01
	events.append(["trick_go", b.id, which])

func _start_trick(b: Bike, which: int) -> void:
	b.trick = which
	b.trick_t = 0.0
	b.trick_dir = signf(b.in_steer) if absf(b.in_steer) > 0.2 else (1.0 if b.trick_dir <= 0.0 else -1.0)
	events.append(["trick_go", b.id, which])

## Seconds until this bike meets the ground, flying on as it is now.
func time_to_ground(b: Bike) -> float:
	var y := b.y
	var vy := b.vy
	var p := b.pos
	var s := b.s
	var td: Vector2 = track.dir[b.idx]
	var ds := td.dot(b.vel) / float(track.step)
	var secs := 0.0
	while secs < 3.0:
		secs += 0.06
		vy -= G_AIR * 0.06
		y += vy * 0.06
		s += ds * 0.06
		if y <= Tracks.ground(track, s, b.d):
			return secs
	return secs

func _land(b: Bike, g: float) -> void:
	b.air = false
	b.y = g
	b.surf = Tracks.surface(track, b.idx, b.d)
	b.grade = _grade(b)
	if b.surf in [Tracks.LAVA, Tracks.GORGE]:
		_crash(b, "lava" if b.surf == Tracks.LAVA else "gorge")
		return
	var under := b.grade * b.f                       # how the ground itself falls away under the bike
	var hit := maxf(0.0, under - b.vy)
	b.squat = clampf(hit * 0.028, 0.0, 0.34)
	b.vy = under
	var long := b.air_t > AIR_MIN
	b.best_air = maxf(b.best_air, b.air_t)
	if b.trick >= 0:
		if b.trick_t < float(TRICKS[b.trick][1]) * 0.84:
			b.trick = -1
			_crash(b, "trick")
			return
		b.done_tricks.append(b.trick)
		b.trick = -1
	var tilt := wrapf(b.pitch - atan(b.grade), -PI, PI)
	if long and (tilt < -0.85 or tilt > 1.15):
		_crash(b, "nose" if tilt < 0.0 else "back")
		return
	if hit > 21.0 and b.human:
		_crash(b, "hard")
		return
	if not b.human and long and rng.randf() < (1.0 - b.skill) * 0.12:
		_crash(b, "trick")          # nobody rides without a mistake
		return
	if b.surf == Tracks.WATER:
		events.append(["splash", b.id, b.f + hit])
	if long:
		var clean := absf(tilt) < 0.34 and hit < 11.0
		var loss := clampf((hit - 11.0) * 0.022, 0.0, 0.22) + clampf((absf(tilt) - 0.4) * 0.35, 0.0, 0.25)
		b.vel *= 1.0 - loss
		b.f *= 1.0 - loss
		if clean:
			b.kick_t = maxf(b.kick_t, 0.16)
			_fill(b, 0.03 + 0.05 * clampf(b.air_t, 0.0, 1.4))
		events.append(["land", b.id, [hit, clean, b.air_t]])
		if not b.done_tricks.is_empty():
			var pts := 0
			for tr in b.done_tricks:
				pts += int(TRICKS[tr][2])
			pts = int(pts * (1.0 + 0.5 * (b.done_tricks.size() - 1)))
			b.tricks_n += b.done_tricks.size()
			b.trick_pts += pts
			_fill(b, pts / 800.0)
			events.append(["trick", b.id, [b.done_tricks.duplicate(), pts]])
	b.done_tricks.clear()

func _fill(b: Bike, by: float) -> void:
	var was := b.boost
	b.boost = clampf(b.boost + by, 0.0, 1.0)
	if was < 1.0 and b.boost >= 1.0:
		events.append(["full", b.id, 0])

func _crash(b: Bike, why: String) -> void:
	if b.crash_t > 0.0 or (b.safe_t > 0.0 and why not in ["lava", "gorge"]):
		return
	b.crash_t = CRASH_T
	b.crash_kind = why
	b.crashes += 1
	b.air = false
	b.trick = -1
	b.done_tricks.clear()
	b.slide = 0.0
	b.wheelie = 0.0
	b.boosting = false
	events.append(["crash", b.id, why])

func _tumble(b: Bike, dt: float) -> void:
	b.crash_t -= dt
	if b.crash_kind in ["lava", "gorge"]:
		b.vel = Vector2.ZERO
	b.vel *= exp(-2.6 * dt)
	b.f = b.vel.length()
	b.pos += b.vel * dt
	_locate(b)
	var lim: float = float(track.lim[b.idx]) - 0.5
	if absf(b.d) > lim:
		var r: Vector2 = track.right[b.idx]
		b.pos -= r * (absf(b.d) - lim) * signf(b.d)
		b.vel -= r * b.vel.dot(r)
		b.d = lim * signf(b.d)
	var g := Tracks.ground(track, b.s, b.d)
	b.vy -= G * dt
	b.y = maxf(g, b.y + b.vy * dt)
	if b.y <= g:
		b.vy = 0.0
	if b.crash_t <= 0.0:
		b.crash_t = 0.0
		_back(b)

## On the bike again, on the trail, rolling (past the lava, not into it).
func _back(b: Bike) -> void:
	var n: int = track.n
	var at := b.s
	for f in track.feats:
		if f.kind in ["lava", "gorge"] and fposmod(b.s - float(f.i) + 4.0, float(n)) < float(f.n) + 2.0:
			at = fposmod(float(f.i + int(f.n)) + 4.0, float(n))
	var lap_was := b.lap
	if at < b.s - n / 2.0:
		lap_was += 1
	var room: float = float(track.hw[int(at) % n]) * 0.6
	_put(b, at, clampf(b.d, -room, room))
	b.lap = lap_was
	b.f = 9.0
	b.vel = b.fwd() * 9.0
	b.safe_t = 1.8
	b.back_t = 1.8
	b.crash_kind = ""
	events.append(["back", b.id, 0])

## The end of the rideable ground: bushes, straw bales, snow walls. They stop you, softly.
func _edges(b: Bike) -> void:
	if track.way:              # nobody rides off the end of a one-way course, or backwards out of the start
		var td: Vector2 = track.dir[b.idx]
		var going := b.vel.dot(td)
		if (b.idx >= int(track.end) - 4 and b.idx < int(track.end) and going > 0.0) or (b.idx >= int(track.end) and b.idx < int(track.end) + 3 and going < 0.0):
			b.vel -= td * going
			b.f = 0.0
	var lim: float = track.lim[b.idx]
	if absf(b.d) <= lim or b.crash_t > 0.0:
		return
	var r: Vector2 = track.right[b.idx] * signf(b.d)
	b.pos -= r * (absf(b.d) - lim)
	b.d = lim * signf(b.d)
	var into := b.vel.dot(r)
	if into > 0.0:
		b.vel -= r * into * 1.25
		var fw := b.fwd()
		b.f = b.vel.dot(fw)
		if into > 2.5:
			b.vel *= 0.84
			b.a = lerp_angle(b.a, (track.dir[b.idx] as Vector2).angle(), 0.25)
			events.append(["edge", b.id, into])
		if into > 15.0 and not b.air:
			_crash(b, "edge")

# ---------- where on the course ----------

func _locate(b: Bike) -> void:
	var n: int = track.n
	var pos: PackedVector3Array = track.pos
	var best := b.idx
	var bx := b.pos.x
	var bz := b.pos.y
	var bd := (pos[best].x - bx) * (pos[best].x - bx) + (pos[best].z - bz) * (pos[best].z - bz)
	for way in [1, -1]:          # walk along the trail while it gets nearer (6 forward, 4 back at most)
		for k in range(1, 7 if way == 1 else 5):
			var j := posmod(b.idx + k * way, n)
			var dx := pos[j].x - bx
			var dz := pos[j].z - bz
			var dd := dx * dx + dz * dz
			if dd < bd:
				bd = dd
				best = j
			elif k > 1:
				break
	if bd > 900.0:      # lost it (thrown far, or a jump in the net): look everywhere
		for j in range(0, n, 2):
			var p: Vector3 = track.pos[j]
			var dd := (p.x - b.pos.x) * (p.x - b.pos.x) + (p.z - b.pos.y) * (p.z - b.pos.y)
			if dd < bd:
				bd = dd
				best = j
	b.idx = best
	var c: Vector3 = track.pos[best]
	var rel := b.pos - Vector2(c.x, c.z)
	var td: Vector2 = track.dir[best]
	# round the inside of a bend the samples stand closer, outside further apart
	var stretch := 1.0 - float(track.curv[best]) * rel.dot(track.right[best])
	b.s = fposmod(best + clampf(rel.dot(td) / float(track.step) / clampf(stretch, 0.35, 2.0), -0.75, 0.75), float(n))
	b.d = rel.dot(track.right[best])

func _where(b: Bike, dt: float) -> void:
	var n: int = track.n
	var was := b.prog
	var now := float(b.lap * n) + b.s
	if now - was < -n * 0.5:
		b.lap += 1
		now += n
	elif now - was > n * 0.5:
		b.lap -= 1
		now -= n
	b.prog = now
	var td: Vector2 = track.dir[b.idx]
	b.wrong_t = b.wrong_t + dt if td.dot(b.fwd()) < -0.3 and b.f > 2.0 else 0.0
	if b.finished:
		return
	# checkpoints in order; the line counts only after all of them
	var per: int = track.checks.size()
	var next_c := b.check % (per + 1)
	if next_c < per:
		var goal := float((b.check / (per + 1)) * n + int(track.checks[next_c]))
		if b.prog >= goal and b.prog < goal + n * 0.3:
			var key := b.check
			if not first_at.has(key):
				first_at[key] = t
				if key == 0:
					holeshot = b.id
					events.append(["holeshot", b.id, 0])
			events.append(["check", b.id, [next_c, t - float(first_at[key])]])
			b.check += 1
			b.check_t = t
	else:
		var goal := float((b.check / (per + 1)) * n + int(track.fin))
		if b.prog >= goal:
			b.check += 1
			_lap(b)

func _lap(b: Bike) -> void:
	var secs := t - b.lap_t0
	b.lap_t0 = t
	b.laps_done.append(secs)
	var best := b.best_lap <= 0.0 or secs < b.best_lap
	if best:
		b.best_lap = secs
	if rule == "free":
		events.append(["lap", b.id, [b.laps_done.size(), secs, best]])
		if track.way:
			b.again_t = AGAIN_T
		return
	var finished := b.laps_done.size() >= laps
	if finished:
		_finish(b)
	else:
		events.append(["lap", b.id, [b.laps_done.size(), secs, best]])

## Knockout: each lap the last one still riding to come over the line goes home, until two are left for the last
## laps. Online the judge waits a moment, so a rival whose message is still on its way is not put out unjustly.
func _judge() -> void:
	if rule != "ko" or not ko_judge or done:
		return
	var riding: Array = bikes.filter(func(o): return not o.out and not o.gone)
	var lap_no := out_count + 1
	if riding.size() <= 2 or lap_no >= rounds():
		return
	var home_n: int = riding.filter(func(o): return _rounds_of(o) >= lap_no).size()
	if home_n < riding.size() - 1:
		return
	if ko_seen_t < 0.0:
		ko_seen_t = t
	if t < ko_seen_t + (KO_WAIT if net else 0.0):
		return
	ko_seen_t = -1.0
	var last: Bike = null
	for o in riding:
		if last == null or _line_t(o, lap_no) > _line_t(last, lap_no):
			last = o
	_knock(last, t)

func _line_t(b: Bike, lap_no: int) -> float:
	if track.way:
		return b.check_t if b.check >= lap_no else INF
	return b.lap_t0 if b.laps_done.size() >= lap_no else INF

## Knockout counts laps; on a one-way course every checkpoint is where the last one goes out.
func rounds() -> int:
	return int(track.checks.size()) + 1 if track.way else laps

func _rounds_of(b: Bike) -> int:
	return b.check if track.way else b.laps_done.size()

const KO_WAIT := 0.35
const AGAIN_T := 2.4
var ko_seen_t := -1.0
var ko_log: Array = []      # who went home and when: [[id, time], ...]; online the judge's phone tells the others

## Another phone's word on who is out.
func net_ko(list: Array) -> void:
	for i in range(ko_log.size(), mini(list.size(), bikes.size() - 1)):
		var m = list[i]
		if not (m is Array) or m.size() < 2 or int(m[0]) < 0 or int(m[0]) >= bikes.size() or bikes[int(m[0])].out:
			return
		_knock(bikes[int(m[0])], float(m[1]))

func _knock(b: Bike, at: float) -> void:
	b.out = true
	out_count += 1
	b.place = bikes.size() - out_count + 1
	b.finish_time = at
	ko_log.append([b.id, snappedf(at, 0.01)])
	_use_word()
	events.append(["knocked", b.id, b.place])

func _finish(b: Bike) -> void:
	b.finished = true
	if not done:      # after the end the time worked out for it stands
		b.finish_time = snappedf(t, 0.001)      # as it goes to the other phones: two in the same thousandth are level on every one
	finish_count += 1
	events.append(["finish", b.id, finish_count])

func lap_of(b: Bike) -> int:
	return clampi(b.laps_done.size(), 0, laps)

func _rank() -> void:
	if done:      # the order of the result card does not move any more
		return
	var order: Array = bikes.filter(func(b): return not b.out)
	order.sort_custom(_before)
	for i in order.size():
		order[i].place = i + 1

func _before(a: Bike, b: Bike) -> bool:
	if a.finished and b.finished:
		return a.finish_time < b.finish_time or (a.finish_time == b.finish_time and a.id < b.id)
	if a.finished != b.finished:
		return a.finished
	if a.gone != b.gone:
		return b.gone
	return a.prog > b.prog or (a.prog == b.prog and a.id < b.id)

func results() -> Array:
	var order := bikes.duplicate()
	order.sort_custom(func(a, b): return a.place < b.place or (a.place == b.place and a.id < b.id))
	return order.map(func(b): return b.id)

## What the result card says about it: the time, or -1 for "out". Online the word has it, the same on every phone.
func final_time(b: Bike) -> float:
	if done and not word.is_empty() and word[2].size() == bikes.size():
		return float(word[2][word[1].find(b.id)])
	return -1.0 if b.out or b.gone else b.finish_time

func _ending(_dt: float) -> void:
	if done:
		return
	var people := bikes.filter(func(b): return (net or b.human or b.remote) and not b.gone and _is_person(b))
	var waiting := people.filter(func(b): return not b.finished and not b.out)
	if waiting.is_empty() and not people.is_empty():
		if human_done_t < 0.0:
			human_done_t = t
	elif people.size() > 1 and people.size() > waiting.size() and people.any(func(b): return b.finished):
		if first_home_t < 0.0:      # one person is home: the others get a while longer, not for ever
			first_home_t = t
		elif t > first_home_t + LATE_T:
			human_done_t = t
	elif rule == "ko" and bikes.filter(func(b): return not b.out).size() == 1:
		human_done_t = t
	var all_in := bikes.filter(func(b): return not b.finished and not b.out and not b.gone).is_empty()
	if all_in or (human_done_t >= 0.0 and t > human_done_t + 0.6):
		_end_race()

func _is_person(b: Bike) -> bool:
	return b.id < people_n

var people_n := 1

func _end_race() -> void:
	if done:
		return
	done = true
	# whoever is still out there gets the time they are on the way to
	for b in bikes:
		if not b.finished and not b.out:
			var left: float = float((laps - 1) * int(track.n) + int(track.fin)) - b.prog
			b.finish_time = t + maxf(left, 0.0) * float(track.step) / (b.top * 0.78)
	var order: Array = bikes.filter(func(b): return not b.out)
	order.sort_custom(func(a, b): return b.gone if a.gone != b.gone else (a.finish_time < b.finish_time or (a.finish_time == b.finish_time and a.id < b.id)))
	for i in order.size():
		order[i].place = i + 1
	_use_word()
	events.append(["over", -1, 0])

# ---------- bikes against bikes ----------

func _bumps() -> void:
	for i in bikes.size():
		var a: Bike = bikes[i]
		if a.out or a.gone or a.crash_t > 0.0 or a.safe_t > 0.0:
			continue
		for j in range(i + 1, bikes.size()):
			var b: Bike = bikes[j]
			if b.out or b.gone or b.crash_t > 0.0 or b.safe_t > 0.0 or absf(a.y - b.y) > 1.3 or (a.remote and b.remote):
				continue
			var gap := b.pos - a.pos
			var far := gap.length()
			if far >= R * 2.0 or far < 0.001:
				continue
			var nrm := gap / far
			var push := (R * 2.0 - far) * 0.5
			var rel := (a.vel - b.vel).dot(nrm)
			if not a.remote:
				a.pos -= nrm * push * (2.0 if b.remote else 1.0)
				if rel > 0.0:
					a.vel -= nrm * rel * 0.62
			if not b.remote:
				b.pos += nrm * push * (2.0 if a.remote else 1.0)
				if rel > 0.0:
					b.vel += nrm * rel * 0.62
			if rel > 4.0:
				events.append(["bump", a.id, b.id])
				for k in [a, b]:
					if not k.remote:
						k.stun_t = 0.35
				if rel > 13.0:              # a hard one from behind takes the front one's back wheel away
					var hurt: Bike = b if a.f > b.f else a
					if not hurt.remote and rng.randf() < 0.35:
						_crash(hurt, "bump")

# ---------- the computer's riders ----------

## Nobody runs away with it: those far ahead of the people ease off a little, those far behind find some more.
func _band(b: Bike) -> float:
	var best := -INF
	for o in bikes:
		if o.id < people_n and not o.out:
			best = maxf(best, o.prog)
	if best == -INF or rule == "free":
		return b.skill
	var gap := (b.prog - best) * float(track.step)
	return b.skill * (1.0 - clampf(gap / 160.0, -0.045, 0.075))

func _think(b: Bike, dt: float) -> void:
	var n: int = track.n
	b.off_t -= dt
	if b.off_t <= 0.0:
		b.off_t = rng.randf_range(2.0, 5.0)
		b.off_to = rng.randf_range(-1.5, 1.5)
	b.off = move_toward(b.off, b.off_to, dt * 0.7)
	var look := 5.0 + b.f * 0.42
	var ti := posmod(int(b.s + look / float(track.step)), n)
	var room: float = float(track.hw[ti])
	var want_d := clampf(line[ti] + b.off * (0.5 if absf(track.curv[ti]) > 0.02 else 1.0) * minf(room / 4.5, 1.0), -room + 0.8, room - 0.8)
	# go round whoever is right in front
	for o in bikes:
		if o.id == b.id or o.out or o.gone:
			continue
		var ahead: float = o.prog - b.prog
		if ahead > 0.0 and ahead < 9.0 and absf(o.d - b.d) < 1.7 and b.f > o.f - 0.5:
			want_d += 1.9 * (1.0 if o.d < 0.0 or (absf(o.d) < 0.5 and b.id % 2 == 0) else -1.0)
	want_d = clampf(want_d, -room + 0.5, room - 0.5)
	var c: Vector3 = track.pos[ti]
	var goal: Vector2 = Vector2(c.x, c.z) + (track.right[ti] as Vector2) * want_d
	var turn := wrapf((goal - b.pos).angle() - b.a, -PI, PI)
	b.in_steer = clampf(turn * 3.4, -1.0, 1.0)
	var dare: float = vmax[(b.idx + 3) % n] * (0.93 + 0.07 * b.skill)
	var home: bool = track.way and (b.finished or b.again_t > 0.0)
	if home:                          # past the finish of a one-way course: roll out and stop before the end, each on its side
		dare = minf(dare, sqrt(2.0 * 9.0 * maxf(float(track.end) - 14.0 - b.id * 5.0 - b.s, 0.0)))
	b.in_gas = b.f < dare
	b.in_brake = b.f > dare + 2.2 and not b.air
	b.in_lean = 0.8 if track.climb[b.idx] > 0.0 and not b.air else 0.0
	if track.run[b.idx] > 0.0 and not home:       # the slope pushes: the brake comes in sooner
		b.in_brake = b.f > dare + 0.6 and not b.air
	var straight: bool = vmax[(b.idx + 30) % n] > b.top * 1.02 and vmax[(b.idx + 8) % n] > b.top * 1.1
	b.in_boost = not b.finished and b.boost > (0.0 if b.boosting else 0.45) and straight and not b.air and (b.place > 1 or b.boost > 0.9)
	b.in_trick = false
	if b.air:
		if b.trick < 0 and b.done_tricks.is_empty() and b.air_t > 0.1 and b.air_t < 0.3 and b.nerve > 0.0:
			var left := time_to_ground(b)
			if rng.randf() < b.nerve * dt * 9.0:
				var pick := -1
				if left > 1.75 and rng.randf() < 0.3:
					pick = DOUBLE
				elif left > 1.2:
					pick = [BACKFLIP, BACKFLIP, FRONTFLIP, ROLL, TAILWHIP, SPIN, HANDSTAND][rng.randi() % 7]
				elif left > 0.86:
					pick = [WHIP, NO_HANDS, HEEL_CLICK, SUPERSEAT, FEET_UP, CAN_CAN][rng.randi() % 6]
				if pick >= 0:
					b.trick_dir = 1.0 if rng.randf() < 0.5 else -1.0
					_start_trick(b, pick)
	elif absf(turn) > 0.5 and b.f > 12.0:
		b.in_trick = true            # late for the bend: hang the back out
	# stuck against something: back up, or be put back
	b.stuck_t = b.stuck_t + dt if not home and b.f < 1.5 and t > 2.0 and b.crash_t <= 0.0 and b.stall_t <= 0.0 else 0.0
	if b.stuck_t > 2.0:
		b.stuck_t = 0.0
		_back(b)

# ---------- online (2 to 4 people; each phone rides its own, the host also the computer's) ----------

func net_setup(p_owned: Array) -> void:
	net = true
	owned = p_owned
	ko_judge = 0 in owned
	for b in bikes:
		b.remote = not (b.id in owned)
		b.n_pos = b.pos
		b.n_y = b.y

func net_pack() -> Array:
	var out: Array = []
	for id in owned:
		var b: Bike = bikes[id]
		var bits := (1 if b.air else 0) | (2 if b.crash_t > 0.0 else 0) | (4 if b.boosting else 0) | (8 if b.finished else 0) | (32 if b.in_gas else 0)
		out.append([id, snappedf(b.pos.x, 0.01), snappedf(b.pos.y, 0.01), snappedf(b.y, 0.01), snappedf(wrapf(b.a, -PI, PI), 0.001), snappedf(b.vel.x, 0.01), snappedf(b.vel.y, 0.01),
			snappedf(b.vy, 0.01), snappedf(b.pitch, 0.01), b.lap, bits, b.trick, snappedf(b.trick_t, 0.01), b.laps_done.size(), snappedf(b.finish_time, 0.001), snappedf(b.slide * b.slide_dir, 0.01), snappedf(b.in_steer, 0.01), snappedf(b.trick_dir, 1.0), snappedf(b.lap_t0, 0.001), b.check, snappedf(b.check_t, 0.001)])
	return out

func net_apply(list: Array) -> void:
	for m in list:
		if not m is Array or m.size() < 18:
			continue
		var id := int(m[0])
		if id < 0 or id >= bikes.size() or id in owned:
			continue
		var b: Bike = bikes[id]
		var p := Vector2(float(m[1]), float(m[2]))
		if not p.is_finite():
			continue
		b.gone = false
		b.n_pos = p
		b.n_y = float(m[3])
		b.n_vel = Vector2(float(m[5]), float(m[6]))
		b.n_age = 0.08
		b.a = float(m[4])
		b.vy = float(m[7])
		b.pitch = float(m[8])
		b.lap = clampi(int(m[9]), -1, 99)
		var bits := int(m[10])
		b.air = bits & 1 != 0
		if bits & 2 and b.crash_t <= 0.0:
			b.crash_kind = "trick"
			b.crash_t = CRASH_T
			events.append(["crash", b.id, "trick"])
		elif not (bits & 2):
			b.crash_t = 0.0
		b.boosting = bits & 4 != 0
		b.in_gas = bits & 32 != 0
		b.trick = clampi(int(m[11]), -1, TRICKS.size() - 1)
		b.trick_t = float(m[12])
		b.lap_t0 = float(m[18]) if m.size() > 18 else t
		if m.size() > 20:
			b.check = clampi(int(m[19]), 0, 999)
			b.check_t = float(m[20])
		while b.laps_done.size() < clampi(int(m[13]), 0, 99):
			b.laps_done.append(0.0)
		b.slide = absf(float(m[15]))
		b.slide_dir = signf(float(m[15])) if b.slide > 0.0 else 1.0
		b.in_steer = clampf(float(m[16]), -1.0, 1.0)
		b.trick_dir = float(m[17])
		if bits & 8 and not b.finished:
			_finish(b)
			if not done:
				b.finish_time = snappedf(float(m[14]), 0.001)

func _remote(b: Bike, dt: float) -> void:
	b.n_age += dt
	if b.crash_t > 0.0:
		b.crash_t = maxf(0.02, b.crash_t - dt)
	if b.trick >= 0:
		b.trick_t += dt
		if b.trick_t > float(TRICKS[b.trick][1]):
			b.trick = -1
	var ahead := minf(b.n_age, 0.7)
	var want := b.n_pos + b.n_vel * ahead
	b.pos += b.n_vel * dt
	b.pos = want if b.pos.distance_to(want) > 14.0 else b.pos.lerp(want, 1.0 - exp(-7.0 * dt))
	b.vel = b.n_vel
	b.f = b.vel.dot(b.fwd())
	var lap_was := b.lap
	_locate(b)
	b.prog = float(lap_was * int(track.n)) + b.s
	var g := Tracks.ground(track, b.s, b.d)
	b.surf = Tracks.surface(track, b.idx, b.d)
	b.rough = absf(b.d) > float(track.hw[b.idx]) + 0.6
	if b.air:
		b.vy -= G_AIR * dt
		b.y = maxf(g, lerpf(b.y + b.vy * dt, maxf(g, b.n_y + b.vy * ahead), 1.0 - exp(-5.0 * dt)))
	else:
		b.y = lerpf(b.y, g, 1.0 - exp(-16.0 * dt))
		b.vy = 0.0
	b.grade = _grade(b)
	b.squat = lerpf(b.squat, 0.0, 1.0 - exp(-7.0 * dt))

## The host is gone: this phone rides the computer's bikes on. / It is back: it takes them again.
func adopt(from_id: int) -> void:
	for i in range(from_id, bikes.size()):
		if not (i in owned):
			owned.append(i)
		bikes[i].remote = false
	ko_judge = true

func release(from_id: int) -> void:
	for i in range(from_id, bikes.size()):
		owned.erase(i)
		bikes[i].remote = true
	ko_judge = 0 in owned

## The word: the order everybody came in, for all phones the same. Each phone's own idea of it can differ (a finish
## still on its way, the computer's bikes still out there), so the phone that judges writes it down when its race ends,
## and every phone that has it sends it on with each message: one that got lost does no harm.
## [seat whose phone wrote it, ids with the winner first, their times (-1 = out; none from a phone with an older game)]
var word: Array = []

func net_word(seat: int) -> Array:
	if word.is_empty() and done and ko_judge:
		var ids := results()
		var times := ids.map(func(id): return snappedf(final_time(bikes[id]), 0.001))
		word = [seat, ids, times]
	return word

## Another phone's word. The first one stands; should two phones have written one, the lower seat's. True = it is new.
func net_hear(w: Array) -> bool:
	if w.size() < 3 or not (w[1] is Array) or not (w[2] is Array) or w[1].size() != bikes.size():
		return false
	var ids: Array = w[1].map(func(x): return int(x))
	for b in bikes:
		if not (b.id in ids):
			return false
	if not word.is_empty() and int(word[0]) <= int(w[0]):
		return false
	word = [int(w[0]), ids, w[2].map(func(x): return snappedf(float(x), 0.001))]
	_use_word()
	return true

func _use_word() -> void:
	if done and not word.is_empty():
		for i in word[1].size():
			bikes[word[1][i]].place = i + 1

func net_leave(id: int) -> void:
	if id >= 0 and id < bikes.size() and not bikes[id].gone and not bikes[id].finished:
		bikes[id].gone = true
		events.append(["left", id, 0])

# ---------- kept and taken up again (a cup, in the middle of a race) ----------

const KEEP := ["y", "vy", "a", "s", "d", "lap", "prog", "boost", "check", "check_t", "lap_t0", "laps_done", "best_lap", "finished", "finish_time", "out", "place", "tricks_n", "trick_pts", "crashes", "best_air", "f", "skill", "nerve"]

## Metres still to ride on a one-way course.
func to_go(b) -> float:
	if b.finished or b.again_t > 0.0:
		return 0.0
	return clampf(float(track.fin) - (b.s if b.s < float(track.end) else b.s - float(track.n)), 0.0, float(track.n)) * float(track.step)

func snapshot() -> Dictionary:
	var list: Array = []
	for b in bikes:
		var one := {}
		for k in KEEP:
			one[k] = b.get(k)
		list.append(one)
	return {"t": t, "bikes": list, "finish_count": finish_count, "out_count": out_count, "laps": laps, "rule": rule, "holeshot": holeshot, "geo": Tracks.GEO}

func restore(d: Dictionary) -> bool:
	var list = d.get("bikes")
	if not list is Array or list.size() != bikes.size() or str(d.get("rule", "")) != rule or int(d.get("laps", 0)) != laps or int(d.get("geo", 1)) != Tracks.GEO:
		return false
	t = float(d.t)
	finish_count = int(d.get("finish_count", 0))
	out_count = int(d.get("out_count", 0))
	holeshot = int(d.get("holeshot", -1))
	for i in bikes.size():
		var b: Bike = bikes[i]
		var one: Dictionary = list[i]
		_put(b, float(one.s), float(one.d))
		for k in KEEP:
			if one.has(k) and k not in ["y", "vy", "s", "d"]:
				var v = one[k]
				b.set(k, int(v) if typeof(b.get(k)) == TYPE_INT else v)
		b.a = (track.dir[b.idx] as Vector2).angle()
		b.vel = b.fwd() * float(one.f)
		b.safe_t = 1.5
		for c in b.check:
			if not first_at.has(c):
				first_at[c] = t
	return true

# ---------- for the rev counter ----------

const GEARS := [0.0, 0.2, 0.38, 0.56, 0.76, 1.08]

func gear_of(b: Bike) -> int:
	var r := absf(b.f) / b.top
	var g := 1
	for i in range(1, GEARS.size() - 1):
		if r > float(GEARS[i]):
			g = i + 1
	return g

func revs_of(b: Bike) -> float:
	if t < 0.0:
		return b.rev
	if b.air or b.crash_t > 0.0:
		return 0.93 if b.in_gas else 0.5
	var g := gear_of(b)
	var lo: float = GEARS[g - 1]
	return clampf(lerpf(0.2 if g == 1 else 0.5, 0.95, (absf(b.f) / b.top - lo) / (float(GEARS[g]) - lo)), 0.0, 1.0)

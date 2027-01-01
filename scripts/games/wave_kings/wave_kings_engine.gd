extends RefCounted

## Wave Kings: the race itself, pure logic (no nodes, runs headless). wave_kings_world.gd shows it.
##
## What makes it a powerboat race and not a car race on blue ground:
##  - the water moves. Its height is a sum of waves running over the course (Tracks.wave); the hull floats on it like on
##    springs, so long swell carries a boat, short chop shakes it, and off a steep crest at speed it flies.
##  - trim: the nose up = less hull in the water = faster, but in chop, with nitro or on a hydroplane the wind gets under
##    it ("wobble" fills) and at last it blows over backwards. The nose down = slower, but it cuts through waves and turns.
##  - a boat slides: it points one way and goes another for a while. The power turn swings the stern round, throws a wall
##    of water and fills the nitro.
##  - every boat leaves a wake: calm, quick water straight behind it (slipstream), two ridges beside it to jump or avoid.
##  - rivers carry everybody along, fall over edges, and have rocks and whirlpools in them.
##  - three hulls (TYPES) that really handle differently: hydroplane, speedboat, jet boat.
##
## Units: metres, seconds. pos = Vector2(x, z); forward = (cos a, sin a); a growing turns right; pitch + = nose up.

const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")

const COUNT_FROM := -3.6
const TOPS := [27.0, 31.0, 35.0]        # top speed by class: Easy, Normal, Hard
const AI_SKILL := [0.86, 0.94, 1.0]
const NAMES := ["You", "Marlo", "Reef", "Tilda", "Buck", "Nova"]
const GP_POINTS := [10, 7, 5, 3, 2, 1]

## top, acc, turn = shares of the usual; hold = how fast it stops sliding sideways; chop = how much waves cost it;
## lift = how readily the wind gets under it; tail = how far the stern comes round in a power turn.
const TYPES := {
	"speed": {"top": 1.0, "acc": 1.0, "turn": 1.0, "hold": 1.0, "chop": 0.65, "lift": 0.8, "tail": 1.0},
	"hydro": {"top": 1.035, "acc": 0.92, "turn": 0.92, "hold": 0.86, "chop": 1.65, "lift": 1.35, "tail": 0.9},
	"jet": {"top": 0.98, "acc": 1.2, "turn": 1.16, "hold": 1.25, "chop": 0.7, "lift": 0.65, "tail": 1.25},
}

const G := 14.5
const LIP_MAX := 10.5                  # m/s upwards off a ramp; what goes beyond counts only a third
const G_AIR := 11.5                    # once it flies it hangs a little longer: time for a trick
const ACC := 12.0
const BRAKE := 17.0
const LAT := 25.0                       # sideways hold of a planing hull, m/s2: how tight a bend can be at a speed
const TURN := 1.9                       # rad/s when slow
const HOLD := 4.6                       # a second: how fast a slide dies away
const FLOAT := 0.28                     # metres a hull sinks in when it carries twice its weight
const BOW := 1.9
const STERN := 1.7
const BEAM := 0.85
const R := {"speed": 1.12, "hydro": 1.42, "jet": 1.1}      # for bumps a boat is three circles in a row, this big: the hulls are 2.2 to 3.1 m wide ...
const APART := 2.05                     # ... and this far from its middle: 6.4 m long
const REV_YELLOW := 0.62                # the start: hold the needle in the yellow until the lights go green
const REV_RED := 0.84
const AIR_MIN := 0.42                   # shorter hops than this are not a jump
const BOOST_USE := 0.34                 # nitro a second
const BOOST_TOP := 1.19
const CRASH_T := 1.75
const LATE_T := 45.0                    # seconds the other people get once the first of them is home
const CAN_BACK := 9.0                   # seconds until a nitro can floats up again
const CAN_FILL := 0.34

const WATER := 0                        # what is under the hull ("surf")
const SHALLOW := 1
const WHITE := 2
const RAMP := 3
const WAKE := 4

enum {ROLL, BACKFLIP, FRONTFLIP, SPIN, WING, DOUBLE, CORK}
## name, seconds, points (new ones go at the end: online the number is sent)
const TRICKS := [["Barrel Roll", 0.92, 260], ["Backflip", 0.98, 320], ["Nose Dive Flip", 1.04, 380], ["Flat Spin", 0.86, 220], ["Wing Wave", 0.52, 100], ["Double Roll", 1.5, 760], ["Corkscrew", 1.42, 640]]
## Pressing again early in one of these makes it a bigger one.
const MORE := {ROLL: DOUBLE, SPIN: CORK}
const TURNS := {ROLL: 1.0, BACKFLIP: 1.0, FRONTFLIP: 1.0, SPIN: 1.0, DOUBLE: 2.0, CORK: 1.0}      # times round

class Boat:
	var id := 0
	var type := "speed"
	var human := false
	var pos := Vector2.ZERO
	var y := 0.0
	var vy := 0.0
	var a := 0.0
	var vel := Vector2.ZERO      # through the water (a current comes on top)
	var f := 0.0                 # speed along the boat
	var s := 0.0                 # place along the lap, samples (0..n)
	var idx := 0
	var d := 0.0                 # metres right of the middle
	var check_t := 0.0           # when it passed the last checkpoint
	var again_t := 0.0           # practice on a river: seconds until it is back at the gate
	var lap := -1                # laps finished; -1 = has not reached the line yet
	var prog := 0.0              # lap * n + s
	var place := 1
	var top := 31.0
	var sea_y := 0.0             # the water under it (waves and all)
	var sea_was := 0.0
	var fresh := true            # just put there: the water has no speed yet
	var grade := 0.0             # slope of the water along the boat
	var side := 0.0              # and across it
	# what the driver does
	var in_steer := 0.0
	var in_lean := 0.0           # -1 = back (nose up), 1 = forward (nose down)
	var in_gas := false
	var in_brake := false
	var in_trick := false        # held on the water = power turn; pressed in the air = a trick
	var in_boost := false
	var trick_edge := false
	# in the air
	var air := false
	var air_t := 0.0
	var air_top := 0.0           # highest above where it left
	var lip_y := 0.0
	var pitch := 0.0
	var roll := 0.0              # how the water tips it (the world adds its lean into a bend)
	var trick := -1
	var trick_t := 0.0
	var trick_dir := 1.0
	var done_tricks: Array = []
	var wobble := 0.0            # 0..1: the wind is under the hull; at 1 it blows over
	var rattle := 0.0            # 0..1: how hard the chop shakes it
	var drift := 0.0             # metres a second the river carries it along
	var assist := true
	# on the water
	var ramp := -1               # the ramp it is on
	var surf := 0
	var rough := false           # in the shallows beside the course
	var slide := 0.0             # 0..1 how far the stern hangs out
	var slide_dir := 1.0
	var slide_t := 0.0
	var trim := 0.0              # -1..1, follows in_lean: + = nose up
	var squat := 0.0             # how deep it is pressed in after a landing
	var draft := 0.0             # 0..1: in the calm water behind another boat
	var chop := 0.0              # swell here, metres
	var boost := 0.35            # the nitro left, 0..1
	var boosting := false
	var kick_t := 0.0            # a short shove (rocket start, clean landing)
	var crash_t := 0.0
	var crash_kind := ""
	var safe_t := 0.0
	var back_t := 0.0            # just put back after a crash: the view shows it
	var stun_t := 0.0
	var wrong_t := 0.0
	var wet_t := 0.0             # a sheet of spray over the bow
	# the start
	var rev := 0.0
	var cooked := false
	var stall_t := 0.0
	# the race
	var check := 0
	var lap_t0 := 0.0
	var laps_done: Array = []
	var best_lap := 0.0
	var finished := false
	var finish_time := 0.0
	var out := false             # knocked out
	var tricks_n := 0
	var trick_pts := 0
	var crashes := 0
	var best_air := 0.0
	# the computer's driver
	var skill := 1.0
	var off := 0.0               # keeps this far from the line everybody wants
	var off_to := 0.0
	var off_t := 0.0
	var nerve := 0.5             # how readily it takes ramps and tries tricks
	var stuck_t := 0.0
	var start_at := 0.0
	var want_d := 0.0
	var think_t := 0.0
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
		return TAU * float(TURNS[trick]) * (u * u * (3.0 - 2.0 * u))

var track: Dictionary
var boats: Array = []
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
var cans := PackedFloat32Array()        # when each nitro can was taken (-99 = it floats there)
var _w := PackedFloat32Array()          # the waves' numbers, flat
# online
var net := false
var owned: Array = []
var ko_judge := true
const KO_WAIT := 0.35
const AGAIN_T := 2.4
var ko_seen_t := -1.0
var ko_log: Array = []                  # who went home and when: [[id, time], ...]; online the judge's phone tells the others
var people_n := 1

## opts: mirror, laps, rule, top, skill, assist, types (one of TYPES for each boat; the computer's are drawn by lot).
func setup(track_i: int, humans: int, p_class: int, solo: bool, n_boats: int = 6, seed_: int = -1, opts: Dictionary = {}) -> void:
	track = Tracks.build(track_i, bool(opts.get("mirror", false)))
	speed_class = clampi(p_class, 0, 2)
	rule = str(opts.get("rule", "race"))
	laps = int(opts.get("laps", track.laps))
	if seed_ < 0:
		rng.randomize()
	else:
		rng.seed = seed_
	var n_ := maxi(humans, 1) if solo else n_boats
	if rule == "ko":
		laps = 1 if track.way else n_ - 1
	_w.clear()
	for q in Tracks.WAVE_K:
		_w.append_array([q.x, q.y, q.z, q.w])
	cans.resize((track.nitro as Array).size())
	cans.fill(-99.0)
	var top: float = opts.get("top", TOPS[speed_class])
	var skill: float = opts.get("skill", AI_SKILL[speed_class])
	var types: Array = opts.get("types", [])
	_plan(top)
	boats.clear()
	for i in n_:
		var b := Boat.new()
		b.id = i
		b.human = i < humans
		b.type = str(types[i]) if i < types.size() and TYPES.has(types[i]) else ["hydro", "speed", "jet"][(i + rng.randi() % 3) % 3]
		b.top = top
		b.skill = clampf(skill + rng.randf_range(-0.05, 0.03), 0.6, 1.02) if not b.human else 1.0
		b.nerve = rng.randf_range(0.25, 0.85)
		b.start_at = rng.randf_range(0.0, 0.32) * (1.4 - skill)
		b.off_to = rng.randf_range(-2.0, 2.0)
		b.assist = bool(opts.get("assist", true)) or not b.human
		boats.append(b)
	# one line across the gate; the player somewhere in the middle
	var order: Array = range(n_)
	if n_ == 6:
		order = [2, 3, 1, 4, 0, 5]      # which place each boat takes
	for i in n_:
		var b: Boat = boats[i]
		var room: float = float(track.hw[posmod(-GRID, int(track.n))]) * 2.0 - 3.4
		var lane := 0.0 if n_ == 1 else lerpf(-room / 2.0, room / 2.0, float(order[i]) / (n_ - 1))
		_put(b, -float(GRID), lane)
		b.lap = -1
		b.prog = -float(GRID)
	t = COUNT_FROM
	_rank()

func boat(id: int) -> Boat:
	return boats[id]

const GRID := 9                 # metres behind the gate

## The computer's plan of the course: the line through the bends and round what stands in the way, and a speed for every
## metre of it.
func _plan(top: float) -> void:
	var n: int = track.n
	line.resize(n)
	vmax.resize(n)
	for i in n:
		var c: float = track.curv[i]
		line[i] = signf(c) * clampf(absf(c) * 40.0, 0.0, 1.0) * (float(track.hw[i]) - 2.5) * 0.62
	for pass_i in 6:
		_soften(line, 11)
	for list in [track.rocks, track.whirls]:
		for r in list:
			if r.get("kind", "") == Tracks.BUOY:
				continue
			var need := float(r.r) * (1.0 if r.has("kind") else 1.5) + 2.3
			var hw: float = track.hw[r.i]
			if absf(line[r.i] - float(r.d)) >= need:
				var s0 := signf(line[r.i] - float(r.d))
				for k in range(-26, 14):
					var j := posmod(int(r.i) + k, n)
					if absf(line[j] - float(r.d)) < need:
						line[j] = float(r.d) + s0 * need
				continue
			var left := float(r.d) - need + hw                 # room between it and each edge
			var right := hw - float(r.d) - need
			var s := 1.0 if right > left else -1.0
			var goal := float(r.d) + s * (need + 0.4)
			for k in range(-46, 26):
				var u := smoothstep(-46.0, -14.0, k) * (1.0 - smoothstep(6.0, 26.0, k))
				var j := posmod(int(r.i) + k, n)
				line[j] = lerpf(line[j], goal, u)
	for pass_i in 3:
		_soften(line, 4)
	for i in n:
		var c := absf(track.curv[i])
		# the bend as the boat takes it: from one side to the other it is wider than the river's own
		var j0 := posmod(i - 12, n)
		var j1 := posmod(i + 12, n)
		var sway := (line[j0] + line[j1] - 2.0 * line[i]) / 144.0
		c = maxf(absf(float(track.curv[i]) + sway), c * 0.72)
		var hold := LAT * 0.86
		vmax[i] = minf(top * 1.3, sqrt(hold / maxf(c, 0.004)))
	for pass_i in 2:                # it has to be slow enough before the bend, not in it
		for k in range(n - 1, -1, -1):
			var after := vmax[(k + 1) % n]
			vmax[k] = minf(vmax[k], sqrt(after * after + 2.0 * 8.5 * float(track.step)))

func _soften(p: PackedFloat32Array, r: int) -> void:
	var n := p.size()
	var q := p.duplicate()
	for i in n:
		p[i] = (q[(i - r + n) % n] + q[i] * 2.0 + q[(i + r) % n]) / 4.0

func _put(b: Boat, s: float, d: float) -> void:
	var n: int = track.n
	b.s = fposmod(s, float(n))
	b.idx = int(b.s) % n
	b.d = d
	var p := Tracks.at(track, b.s, d)
	b.pos = Vector2(p.x, p.z)
	b.vy = 0.0
	b.a = (track.dir[b.idx] as Vector2).angle()
	b.vel = Vector2.ZERO
	b.f = 0.0
	b.air = false
	b.air_t = 0.0
	b.trick = -1
	b.ramp = -1
	b.done_tricks.clear()
	b.want_d = d
	b.y = water(b.pos.x, b.pos.y, b.s)
	b.fresh = true
	b.pitch = 0.0
	b.roll = 0.0

## The height of the water at (x, z), near sample s, now.
func water(x: float, z: float, s: float) -> float:
	var g: PackedFloat32Array = track.g
	var n: int = track.n
	var i := int(floor(s))
	var u := s - i
	i = posmod(i, n)
	var p := i * Tracks.G_N
	var q := p + Tracks.G_N if i + 1 < n else 0
	var amp := g[p + 1] + (g[q + 1] - g[p + 1]) * u
	var chop := amp / (1.0 + 2.2 * amp)
	return g[p] + (g[q] - g[p]) * u \
		+ amp * (_w[3] * sin(_w[0] * x + _w[1] * z - _w[2] * t + 0.3) + _w[7] * sin(_w[4] * x + _w[5] * z - _w[6] * t + 1.9)) \
		+ chop * (_w[11] * sin(_w[8] * x + _w[9] * z - _w[10] * t + 4.1) + _w[15] * sin(_w[12] * x + _w[13] * z - _w[14] * t + 2.7))

# ---------- a step ----------

func step(dt: float) -> void:
	var was := t
	t += dt
	for sec in 3:
		if was < sec - 3.0 and t >= sec - 3.0:
			events.append(["count", -1, 3 - sec])
	for b in boats:
		if t < 0.0:
			_grid(b, dt)
			_float(b, dt)
		elif was < 0.0:
			_launch(b)
	if was < 0.0 and t >= 0.0:
		events.append(["go", -1, 0])
	if t < 0.0:
		return
	_wakes()
	for b in boats:
		if b.out or b.gone:
			continue
		if b.remote:
			_remote(b, dt)
			continue
		if b.again_t > 0.0:            # over the finish in practice: it runs out, then waits at the gate again
			b.again_t -= dt
			if b.again_t <= 0.0:
				_put(b, float(track.n) - GRID, 0.0)      # still the same lap: the count goes on over the gate
				b.crash_t = 0.0
				b.lap_t0 = t
				b.boost = maxf(b.boost, 0.35)
				events.append(["again", b.id, 0])
		if not b.human or b.finished or b.again_t > 0.0:
			_think(b, dt)
		_run(b, dt)
		_where(b, dt)
		_cans(b)
	_bumps()
	_judge()
	_rank()
	if rule != "free":
		_ending(dt)

## On the grid the gas turns the needle: hold it in the yellow until the gate drops.
func _grid(b: Boat, dt: float) -> void:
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

func _launch(b: Boat) -> void:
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

## Who runs in whose wake: straight behind another boat the water lies flat and pulls you along; its two ridges, a little
## further out, throw you up.
func _wakes() -> void:
	for b in boats:
		b.draft = maxf(0.0, b.draft - 0.05)
		b.surf = WATER if b.surf == WAKE else b.surf
		if b.remote or b.out or b.gone or b.air or b.crash_t > 0.0 or b.f < 8.0:
			continue
		for o in boats:
			if o.id == b.id or o.out or o.gone or o.air or o.f < 10.0 or o.crash_t > 0.0:
				continue
			var ds: float = o.prog - b.prog
			if ds < 3.0 or ds > 42.0:
				continue
			var fw: Vector2 = o.fwd()
			var rel: Vector2 = b.pos - o.pos
			var back := -rel.dot(fw)
			if back < 3.0 or back > 42.0:
				continue
			var out_ := absf(rel.dot(Vector2(-fw.y, fw.x)))
			var ridge := 1.5 + back * 0.16
			if out_ < ridge * 0.7:
				b.draft = maxf(b.draft, 1.0 - smoothstep(26.0, 42.0, back))
			elif absf(out_ - ridge) < 0.75:
				var k := (1.0 - absf(out_ - ridge) / 0.75) * (1.0 - back / 46.0)
				if b.ramp < 0 and b.vy < 1.6:
					b.vy += 0.95 * k * clampf(b.f / b.top, 0.0, 1.2)
				b.rattle = maxf(b.rattle, 0.5 * k)
				b.surf = WAKE

func _run(b: Boat, dt: float) -> void:
	b.safe_t = maxf(0.0, b.safe_t - dt)
	b.back_t = maxf(0.0, b.back_t - dt)
	b.kick_t = maxf(0.0, b.kick_t - dt)
	b.stall_t = maxf(0.0, b.stall_t - dt)
	b.stun_t = maxf(0.0, b.stun_t - dt)
	b.wet_t = maxf(0.0, b.wet_t - dt)
	b.squat = lerpf(b.squat, 0.0, 1.0 - exp(-5.0 * dt))
	if b.crash_t > 0.0:
		b.wobble = 0.0
		b.rattle = 0.0
		_tumble(b, dt)
		return
	var fw := b.fwd()
	var sd := Vector2(-fw.y, fw.x)
	b.f = b.vel.dot(fw)
	var lat := b.vel.dot(sd)
	var edge := b.in_trick and not b.trick_edge
	b.trick_edge = b.in_trick
	b.boosting = b.in_boost and b.boost > 0.0 and b.stall_t <= 0.0 and not b.finished
	if b.boosting:
		b.boost = maxf(0.0, b.boost - BOOST_USE * dt)
		if b.boost <= 0.0:
			b.boosting = false
	if b.air:
		_fly(b, dt, edge)
		b.a += b.in_steer * 0.6 * dt      # in the air the rudder has only the wind to push against
		var sp := b.vel.length()
		if sp > 1.0:
			var want := b.vel.angle() + clampf(wrapf(b.a - b.vel.angle(), -PI, PI), -0.5, 0.5) * 0.4 * dt
			b.vel = Vector2.from_angle(want) * (sp + (3.0 * dt if b.boosting else 0.0))
	else:
		_drive(b, dt, fw, sd, lat)
	if b.crash_t > 0.0:
		return
	# ---- move: through the water, and with it
	b.pos += b.vel * dt
	if not b.air:
		b.drift = Tracks.val(track, b.s, 5)
		if b.drift > 0.0:
			b.pos += (track.dir[b.idx] as Vector2) * b.drift * dt
		for w in track.whirls:
			var to: Vector2 = w.pos - b.pos
			var far := to.length()
			var reach := float(w.r) * 1.7
			if far < reach and far > 0.1:
				var k := 1.0 - far / reach
				b.pos += (to / far * 6.5 + Vector2(-to.y, to.x) / far * 5.0) * k * dt
				b.a += 1.5 * k * dt
				b.f -= 6.0 * k * dt
				b.vel *= 1.0 - 0.3 * k * dt
				b.rattle = maxf(b.rattle, k)
	_locate(b)
	_rocks(b)
	_float(b, dt)
	_edges(b)

func _drive(b: Boat, dt: float, fw: Vector2, sd: Vector2, lat: float) -> void:
	var ty: Dictionary = TYPES[b.type]
	b.chop = Tracks.val(track, b.s, 1)
	var white := Tracks.val(track, b.s, 4)
	b.rough = absf(b.d) > float(track.hw[b.idx]) + 0.4 and not track.walls
	if b.surf != WAKE or b.ramp >= 0:
		b.surf = RAMP if b.ramp >= 0 else (SHALLOW if b.rough else (WHITE if white > 0.45 else WATER))
	var up := clampf(-b.in_lean, 0.0, 1.0)
	var down := clampf(b.in_lean, 0.0, 1.0)
	b.trim = move_toward(b.trim, -b.in_lean, dt * 4.0)
	var sea := (maxf(b.chop - 0.10, 0.0) + white * 0.24) * (1.0 - 0.45 * b.draft)      # the boat ahead has flattened it
	# ---- speed
	var top := b.top * float(ty.top)
	top *= 1.0 + 0.045 * up - 0.03 * down
	top *= 1.0 - clampf(sea * 0.21 * float(ty.chop) * (1.0 - 0.55 * down + 0.35 * up), 0.0, 0.3)
	top *= 1.0 + 0.045 * b.draft
	if b.rough:
		top *= 0.66 if b.type != "jet" else 0.78        # a jet boat has no propeller to foul in the shallows
	if b.boosting or b.kick_t > 0.0:
		top *= BOOST_TOP
	if not b.human:
		top *= _band(b)
	var gas := b.in_gas and b.stall_t <= 0.0
	if b.in_brake:
		b.f = move_toward(b.f, -4.0, (BRAKE if b.f > 0.0 else 5.0) * dt)
	elif gas:
		if b.f < top:
			var pull := ACC * float(ty.acc) * (1.8 if b.boosting or b.kick_t > 0.0 else 1.0)
			# getting up on the plane: heavy at first, then the hull breaks free
			pull *= lerpf(0.72, 1.0, smoothstep(5.0, 13.0, b.f))
			b.f += pull * maxf(0.05, 1.0 - pow(maxf(b.f, 0.0) / top, 2.4)) * dt
		else:
			b.f = move_toward(b.f, top, 6.0 * dt)
	else:
		b.f = move_toward(b.f, 0.0, 5.0 * dt)
		if b.f > top:
			b.f = move_toward(b.f, top, 6.0 * dt)
	b.f -= G * 0.35 * clampf(b.grade, -0.35, 0.35) * dt * (1.0 if absf(b.f) > 1.0 else 0.0)
	# ---- the chop
	var quick := clampf(b.f / b.top, 0.0, 1.25)
	b.rattle = move_toward(b.rattle, clampf(sea * 1.5 * float(ty.chop) * quick * (1.0 - 0.45 * down), 0.0, 1.0), dt * 3.0)
	# ---- the wind under the hull: nose up at speed, worse in waves and with nitro. Let the stick go and it settles
	var fast := clampf((quick - 0.86) / 0.2, 0.0, 1.0)
	var risk := fast * (up * (0.17 + sea * 0.95 + (0.22 if b.boosting else 0.0)) + (0.12 if b.boosting and b.type == "hydro" and down < 0.2 else 0.0)) * float(ty.lift)
	risk *= [0.55, 0.9, 1.1][clampi(speed_class, 0, 2)]
	if b.finished or not b.human:
		risk = 0.0
	b.wobble = clampf(b.wobble + (risk if risk > 0.0 else -(0.75 + 0.6 * down)) * dt, 0.0, 1.0)
	if b.wobble >= 1.0:
		_crash(b, "blow")
		return
	# ---- the power turn: the stern swings out, the boat comes round quicker and loses a little speed
	var want_slide: bool = b.in_trick and absf(b.in_steer) > 0.25 and b.f > 10.0
	if want_slide and b.slide < 0.1:
		b.slide_dir = signf(b.in_steer)
		b.slide_t = 0.0
	b.slide = move_toward(b.slide, 1.0 if want_slide else 0.0, dt * (4.0 if want_slide else 3.0))
	if b.slide > 0.5:
		b.slide_t += dt
		b.f -= 2.4 * dt
		_fill(b, 0.075 * dt)
	# ---- turning
	var v := absf(b.f)
	var grip := LAT * float(ty.turn) * (1.0 + 0.12 * down - 0.14 * up) * (1.0 + 0.42 * b.slide * float(ty.tail)) * (0.6 if b.stun_t > 0.0 else 1.0)
	if b.ramp >= 0:
		grip *= 0.25
	var rate := minf(TURN * float(ty.turn), grip / maxf(v, 1.0)) * clampf(v / 5.0, 0.12 if gas else 0.0, 1.0) * (signf(b.f) if absf(b.f) > 0.5 else 1.0)
	b.a += b.in_steer * rate * dt
	b.a += (sin(t * 11.0 + b.id * 2.0) * b.wobble * b.wobble * 0.5 + sin(t * 7.3 + b.id) * b.rattle * 0.10) * dt
	lat *= exp(-HOLD * float(ty.hold) * lerpf(1.0, 0.55, b.slide) * dt)
	fw = b.fwd()
	sd = Vector2(-fw.y, fw.x)
	b.vel = fw * b.f + sd * lat

## Up and down: the hull on the moving water, the ramps, the leaps.
func _float(b: Boat, dt: float) -> void:
	var fw := b.fwd()
	var td: Vector2 = track.dir[b.idx]
	var ds := td.dot(fw) / float(track.step)
	var bow := water(b.pos.x + fw.x * BOW, b.pos.y + fw.y * BOW, b.s + ds * BOW)
	var stern := water(b.pos.x - fw.x * STERN, b.pos.y - fw.y * STERN, b.s - ds * STERN)
	var sea := bow * 0.45 + stern * 0.55
	var rise := 0.0 if b.fresh else clampf((sea - b.sea_y) / dt, -16.0, 16.0)
	b.fresh = false
	b.sea_y = sea
	b.grade = clampf((bow - stern) / (BOW + STERN), -0.7, 0.7)
	# ---- a ramp under it?
	var was := b.ramp
	b.ramp = _on_ramp(b, sea)
	if b.ramp >= 0:
		var r: Dictionary = track.ramps[b.ramp]
		var u := (b.pos - (r.pos as Vector2)).dot(r.dir)
		var h := float(r.y) + Tracks.ramp_h(float(r.h), u) + 0.10
		var steep := (Tracks.ramp_h(float(r.h), u + 0.5) - Tracks.ramp_h(float(r.h), u - 0.5))
		var along := b.vel.dot(r.dir)
		if h >= b.y - 0.35:
			b.air = false
			b.y = maxf(h, sea)
			b.vy = steep * maxf(along, 0.0)
			b.grade = steep * signf(fw.dot(r.dir))
			b.pitch = lerp_angle(b.pitch, atan(b.grade), 1.0 - exp(-14.0 * dt))
			b.roll = lerpf(b.roll, 0.0, 1.0 - exp(-10.0 * dt))
			return
		b.ramp = -1
	if was >= 0 and not b.air and b.vy > 1.5:             # over the lip
		b.vy *= 1.12 - 0.16 * b.in_lean                   # nose up at the lip = higher
		if b.vy > LIP_MAX:
			b.vy = LIP_MAX + (b.vy - LIP_MAX) * 0.3
		_leave(b)
	# ---- floating
	var im := sea - b.y                                    # + = pressed in
	if im > -FLOAT:
		var push := rise - b.vy
		var lift := G * (1.0 + im / FLOAT) + push * ((6.0 + 2.0 * maxf(b.in_lean, 0.0)) if push > 0.0 else 2.4)
		if b.air and b.vy < rise and im > -0.06:
			_land(b, push)
			if b.crash_t > 0.0:
				return
			lift = G + push * 9.0
		b.vy += (maxf(lift, 0.0) - G) * dt
		b.vy = maxf(b.vy, rise - 9.0) if im > 0.5 else b.vy
	else:
		b.vy -= (G_AIR if b.air else G) * dt
	b.y = maxf(b.y + b.vy * dt, sea - 0.75)
	if b.air:
		b.air_t += dt
		b.air_top = maxf(b.air_top, b.y - b.lip_y)
	elif b.y - sea > 0.42:
		_leave(b)
	# ---- how it lies
	if not b.air:
		var fw_r := Vector2(-fw.y, fw.x)
		var tip := water(b.pos.x + fw_r.x * BEAM, b.pos.y + fw_r.y * BEAM, b.s) - water(b.pos.x - fw_r.x * BEAM, b.pos.y - fw_r.y * BEAM, b.s)
		b.side = tip / (BEAM * 2.0)
		var plane := smoothstep(4.0, 14.0, b.f)
		var hump := smoothstep(3.0, 9.0, b.f) * (1.0 - smoothstep(9.0, 17.0, b.f))      # coming up on the plane the bow rears
		var lie := atan(b.grade) * 0.85 + 0.035 * plane + 0.13 * hump + 0.075 * b.trim * plane + 0.16 * b.wobble * b.wobble
		b.pitch = lerp_angle(b.pitch, lie, 1.0 - exp(-9.0 * dt))
		b.roll = lerpf(b.roll, atan(b.side) * 0.8, 1.0 - exp(-8.0 * dt))

func _leave(b: Boat) -> void:
	b.air = true
	b.air_t = 0.0
	b.air_top = 0.0
	b.lip_y = b.y
	b.done_tricks.clear()

func _on_ramp(b: Boat, sea: float) -> int:
	for k in track.ramps.size():
		var r: Dictionary = track.ramps[k]
		if mini(posmod(b.idx - int(r.i), track.n), posmod(int(r.i) - b.idx, track.n)) > 24:
			continue
		var rel: Vector2 = b.pos - r.pos
		var u := rel.dot(r.dir)
		var v := rel.dot(Vector2(-r.dir.y, r.dir.x))
		if u < -0.4 or u > Tracks.RAMP_L or absf(v) > float(r.w) + 0.5:
			continue
		var h := float(r.y) + Tracks.ramp_h(float(r.h), u)
		if b.y < h - 0.95 and b.ramp != k:                  # it came from the side or from behind: the ramp is a wall
			var out_ := float(r.w) + 0.5 - absf(v)
			var past := Tracks.RAMP_L - u
			var n_: Vector2 = Vector2(-r.dir.y, r.dir.x) * signf(v) if out_ < past else r.dir
			b.pos += n_ * minf(out_, past)
			var into := -b.vel.dot(n_)
			if into > 0.0:
				b.vel += n_ * into * 1.3
				if into > 4.0:
					b.vel *= 0.8
					events.append(["edge", b.id, into])
			continue
		return k
	return -1

func _fly(b: Boat, dt: float, edge: bool) -> void:
	b.slide = move_toward(b.slide, 0.0, dt * 4.0)
	b.wobble = maxf(0.0, b.wobble - dt * 0.4)
	b.rattle = 0.0
	b.roll = lerpf(b.roll, 0.0, 1.0 - exp(-3.0 * dt))
	if b.trick >= 0:
		b.trick_t += dt
		if b.trick_t >= float(TRICKS[b.trick][1]):
			b.done_tricks.append(b.trick)
			b.trick = -1
		elif edge and MORE.has(b.trick) and b.trick_t < 0.6 * float(TRICKS[b.trick][1]):
			_more(b, int(MORE[b.trick]))
	elif edge and b.air_t > 0.06:
		_start_trick(b, _which(b))
	# the nose: the stick turns it; with balance help it follows the flight by itself
	var fly := atan2(b.vy, maxf(b.vel.length(), 4.0)) * 0.8
	if absf(b.in_lean) > 0.2 and b.trick < 0:
		b.pitch -= b.in_lean * 1.9 * dt
	elif b.assist:
		b.pitch = move_toward(b.pitch, fly, 1.5 * dt)
	else:
		b.pitch += (0.16 if b.pitch > 0.0 else -0.16) * dt      # the wind takes it the way it already points
	b.pitch = clampf(b.pitch, -1.5, 1.6)

func _which(b: Boat) -> int:
	if absf(b.in_steer) > 0.4:
		return ROLL
	if b.in_lean < -0.4:
		return BACKFLIP
	if b.in_lean > 0.4:
		return FRONTFLIP
	return SPIN if time_to_water(b) > float(TRICKS[SPIN][1]) * 1.05 else WING

## Seconds until this boat meets the water, flying on as it is now.
func time_to_water(b: Boat) -> float:
	var y := b.y
	var vy := b.vy
	var s := b.s
	var ds := (track.dir[b.idx] as Vector2).dot(b.vel) / float(track.step)
	var secs := 0.0
	while secs < 3.0:
		secs += 0.06
		vy -= G_AIR * 0.06
		y += vy * 0.06
		s += ds * 0.06
		if y <= Tracks.val(track, s, 0):
			return secs
	return secs

func _start_trick(b: Boat, which: int) -> void:
	b.trick = which
	b.trick_t = 0.0
	b.trick_dir = signf(b.in_steer) if absf(b.in_steer) > 0.2 else (1.0 if b.trick_dir <= 0.0 else -1.0)
	events.append(["trick_go", b.id, which])

## A roll becomes a double, a spin a corkscrew: it goes on from where it is, never with a jerk.
func _more(b: Boat, which: int) -> void:
	var was := b.turned()
	b.trick = which
	b.trick_t = 0.0
	while b.turned() < was and b.trick_t < 1.0:
		b.trick_t += 0.01
	events.append(["trick_go", b.id, which])

## Back on the water, `hit` m/s hard.
func _land(b: Boat, hit: float) -> void:
	b.air = false
	b.squat = clampf(hit * 0.03, 0.0, 0.4)
	var long := b.air_t > AIR_MIN
	b.best_air = maxf(b.best_air, b.air_t)
	if b.trick >= 0:
		if b.trick_t < float(TRICKS[b.trick][1]) * 0.82:
			b.trick = -1
			_crash(b, "trick")
			return
		b.done_tricks.append(b.trick)
		b.trick = -1
	var tilt := wrapf(b.pitch - atan(b.grade), -PI, PI)
	if long and (tilt < -0.72 or tilt > 1.05):
		_crash(b, "nose" if tilt < 0.0 else "blow")
		return
	if not b.human and long and rng.randf() < (1.0 - b.skill) * 0.10:
		_crash(b, "trick")          # nobody drives without a mistake
		return
	if hit > 2.5:
		b.wet_t = 0.5
		events.append(["splash", b.id, b.f * 0.5 + hit])
	if long:
		var clean := tilt > -0.22 and tilt < 0.36
		var loss := clampf((hit - 11.0) * 0.012, 0.0, 0.12) + clampf((absf(tilt) - 0.3) * 0.4, 0.0, 0.28)
		b.vel *= 1.0 - loss
		b.f *= 1.0 - loss
		if clean:
			b.kick_t = maxf(b.kick_t, 0.22)
			_fill(b, 0.03 + 0.05 * clampf(b.air_t, 0.0, 1.6))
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

func _fill(b: Boat, by: float) -> void:
	var was := b.boost
	b.boost = clampf(b.boost + by, 0.0, 1.0)
	if was < 1.0 and b.boost >= 1.0:
		events.append(["full", b.id, 0])

func _cans(b: Boat) -> void:
	if b.crash_t > 0.0 or b.finished:
		return
	for k in track.nitro.size():
		if t - cans[k] < CAN_BACK:
			continue
		var c: Dictionary = track.nitro[k]
		if absf(c.pos.x - b.pos.x) < 2.3 and absf(c.pos.y - b.pos.y) < 2.3 and b.y - b.sea_y < 1.6:
			cans[k] = t
			_fill(b, CAN_FILL)
			events.append(["can", b.id, k])

func _crash(b: Boat, why: String) -> void:
	if b.crash_t > 0.0 or b.safe_t > 0.0:
		return
	b.crash_t = CRASH_T
	b.crash_kind = why
	b.crashes += 1
	b.air = false
	b.ramp = -1
	b.trick = -1
	b.done_tricks.clear()
	b.slide = 0.0
	b.wobble = 0.0
	b.boosting = false
	if why == "blow":                    # it takes off backwards
		b.vy = 6.5
	events.append(["crash", b.id, why])

func _tumble(b: Boat, dt: float) -> void:
	b.crash_t -= dt
	b.vel *= exp(-2.2 * dt)
	b.f = b.vel.length()
	b.pos += b.vel * dt
	_locate(b)
	var lim: float = float(track.lim[b.idx]) - 0.8
	if absf(b.d) > lim:
		var r: Vector2 = track.right[b.idx]
		b.pos -= r * (absf(b.d) - lim) * signf(b.d)
		b.vel -= r * b.vel.dot(r)
		b.d = lim * signf(b.d)
	b.sea_y = water(b.pos.x, b.pos.y, b.s)
	b.vy -= G * dt
	b.y = maxf(b.sea_y - 0.15, b.y + b.vy * dt)
	if b.y <= b.sea_y - 0.14:
		b.vy = maxf(b.vy, 0.0)
	if b.crash_t <= 0.0:
		b.crash_t = 0.0
		_back(b)

## Right way up again, in clear water, running.
func _back(b: Boat) -> void:
	var lap_was := b.lap
	var room: float = float(track.hw[b.idx]) * 0.6
	var d := clampf(b.d, -room, room)
	for r in track.rocks:
		var ahead := posmod(int(r.i) - b.idx, int(track.n))
		if ahead < 24 and absf(float(r.d) - d) < float(r.r) + 2.0:
			d = float(r.d) + (1.0 if float(r.d) < 0.0 else -1.0) * (float(r.r) + 2.6)
	for r in track.ramps:
		var past := posmod(b.idx - int(r.i), int(track.n))
		if past <= int(Tracks.RAMP_L) + 2 and absf(float(r.d) - d) < float(r.w) + 1.5:
			d = float(r.d) + (1.0 if float(r.d) < 0.0 else -1.0) * (float(r.w) + 2.0)
	_put(b, b.s, d)
	b.lap = lap_was
	b.f = 11.0
	b.vel = b.fwd() * 11.0
	b.safe_t = 1.8
	b.back_t = 1.8
	b.crash_kind = ""
	events.append(["back", b.id, 0])

## What stands in the water. A glancing touch pushes the boat off; head on at speed it is a wreck.
func _rocks(b: Boat) -> void:
	for r in track.rocks:
		var reach := float(r.r) + 0.95
		var gap: Vector2 = b.pos + b.fwd() * 1.1 - r.pos
		var far := gap.length()
		var gap2: Vector2 = b.pos - b.fwd() * 1.2 - r.pos
		if gap2.length() < far:
			gap = gap2
			far = gap2.length()
		if far >= reach or far < 0.01 or b.y - float(r.y) > float(r.r) * 0.9 + 0.8:
			continue
		var nrm := gap / far
		b.pos += nrm * (reach - far)
		var into := -b.vel.dot(nrm)
		if into <= 0.0:
			continue
		b.vel += nrm * into * 1.35
		b.f = b.vel.dot(b.fwd())
		b.d = (b.pos - Vector2(track.pos[b.idx].x, track.pos[b.idx].z)).dot(track.right[b.idx])
		if into > 13.0 and r.kind != Tracks.BUOY:
			_crash(b, "rock")
		elif into > 2.5:
			b.vel *= 0.86
			b.stun_t = 0.3
			events.append(["edge", b.id, into])

## The shore, the quay: they stop you, softly.
func _edges(b: Boat) -> void:
	if track.way:              # nobody leaves over the end of a river, or backwards out of the start
		var td: Vector2 = track.dir[b.idx]
		var going := b.vel.dot(td)
		if (b.idx >= int(track.end) - 6 and b.idx < int(track.end) and (going > 0.0 or b.drift > 0.0)) or (b.idx >= int(track.end) and b.idx < int(track.end) + 5 and going < 0.0):
			b.vel -= td * going
			b.pos -= td * b.drift * 0.0167
			b.f = 0.0
	var lim: float = float(track.lim[b.idx]) - 0.9
	if absf(b.d) <= lim or b.crash_t > 0.0:
		return
	var r: Vector2 = track.right[b.idx] * signf(b.d)
	b.pos -= r * (absf(b.d) - lim)
	b.d = lim * signf(b.d)
	var into := b.vel.dot(r)
	if into > 0.0:
		b.vel -= r * into * 1.25
		b.f = b.vel.dot(b.fwd())
		if into > 2.5:
			b.vel *= 0.86
			b.a = lerp_angle(b.a, (track.dir[b.idx] as Vector2).angle(), 0.25)
			events.append(["edge", b.id, into])
		if into > 19.0 and not b.air:
			_crash(b, "edge")

# ---------- where on the course ----------

func _locate(b: Boat) -> void:
	var n: int = track.n
	var pos: PackedVector3Array = track.pos
	var best := b.idx
	var bx := b.pos.x
	var bz := b.pos.y
	var bd := (pos[best].x - bx) * (pos[best].x - bx) + (pos[best].z - bz) * (pos[best].z - bz)
	for way in [1, -1]:          # go along the course while it gets nearer (6 forward, 4 back at most)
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

func _where(b: Boat, dt: float) -> void:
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

func _lap(b: Boat) -> void:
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
	var riding: Array = boats.filter(func(o): return not o.out and not o.gone)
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
	var last: Boat = null
	for o in riding:
		if last == null or _line_t(o, lap_no) > _line_t(last, lap_no):
			last = o
	_knock(last, t)

func _line_t(b: Boat, lap_no: int) -> float:
	if track.way:
		return b.check_t if b.check >= lap_no else INF
	return b.lap_t0 if b.laps_done.size() >= lap_no else INF

## Knockout counts laps; on a one-way course every checkpoint is where the last one goes out.
func rounds() -> int:
	return int(track.checks.size()) + 1 if track.way else laps

func _rounds_of(b: Boat) -> int:
	return b.check if track.way else b.laps_done.size()

## Another phone's word on who is out.
func net_ko(list: Array) -> void:
	for i in range(ko_log.size(), mini(list.size(), boats.size() - 1)):
		var m = list[i]
		if not (m is Array) or m.size() < 2 or int(m[0]) < 0 or int(m[0]) >= boats.size() or boats[int(m[0])].out:
			return
		_knock(boats[int(m[0])], float(m[1]))

func _knock(b: Boat, at: float) -> void:
	b.out = true
	out_count += 1
	b.place = boats.size() - out_count + 1
	b.finish_time = at
	ko_log.append([b.id, snappedf(at, 0.01)])
	_use_word()
	events.append(["knocked", b.id, b.place])

func _finish(b: Boat) -> void:
	b.finished = true
	if not done:      # after the end the time worked out for it stands
		b.finish_time = snappedf(t, 0.001)      # as it goes to the other phones: two in the same thousandth are level on every one
	finish_count += 1
	events.append(["finish", b.id, finish_count])

func lap_of(b: Boat) -> int:
	return clampi(b.laps_done.size(), 0, laps)

func _rank() -> void:
	if done:      # the order of the result card does not move any more
		return
	var order: Array = boats.filter(func(b): return not b.out)
	order.sort_custom(_before)
	for i in order.size():
		order[i].place = i + 1

func _before(a: Boat, b: Boat) -> bool:
	if a.finished and b.finished:
		return a.finish_time < b.finish_time or (a.finish_time == b.finish_time and a.id < b.id)
	if a.finished != b.finished:
		return a.finished
	if a.gone != b.gone:
		return b.gone
	return a.prog > b.prog or (a.prog == b.prog and a.id < b.id)

func results() -> Array:
	var order := boats.duplicate()
	order.sort_custom(func(a, b): return a.place < b.place or (a.place == b.place and a.id < b.id))
	return order.map(func(b): return b.id)

## What the result card says about it: the time, or -1 for "out". Online the word has it, the same on every phone.
func final_time(b: Boat) -> float:
	if done and not word.is_empty() and word[2].size() == boats.size():
		return float(word[2][word[1].find(b.id)])
	return -1.0 if b.out or b.gone else b.finish_time

func _ending(_dt: float) -> void:
	if done:
		return
	var people := boats.filter(func(b): return (net or b.human or b.remote) and not b.gone and _is_person(b))
	var waiting := people.filter(func(b): return not b.finished and not b.out)
	if waiting.is_empty() and not people.is_empty():
		if human_done_t < 0.0:
			human_done_t = t
	elif people.size() > 1 and people.size() > waiting.size() and people.any(func(b): return b.finished):
		if first_home_t < 0.0:      # one person is home: the others get a while longer, not for ever
			first_home_t = t
		elif t > first_home_t + LATE_T:
			human_done_t = t
	elif rule == "ko" and boats.filter(func(b): return not b.out).size() == 1:
		human_done_t = t
	var all_in := boats.filter(func(b): return not b.finished and not b.out and not b.gone).is_empty()
	if all_in or (human_done_t >= 0.0 and t > human_done_t + 0.6):
		_end_race()

func _is_person(b: Boat) -> bool:
	return b.id < people_n

func _end_race() -> void:
	if done:
		return
	done = true
	# whoever is still out there gets the time they are on the way to
	for b in boats:
		if not b.finished and not b.out:
			var left: float = float((laps - 1) * int(track.n) + int(track.fin)) - b.prog
			b.finish_time = t + maxf(left, 0.0) * float(track.step) / (b.top * 0.78)
	var order: Array = boats.filter(func(b): return not b.out)
	order.sort_custom(func(a, b): return b.gone if a.gone != b.gone else (a.finish_time < b.finish_time or (a.finish_time == b.finish_time and a.id < b.id)))
	for i in order.size():
		order[i].place = i + 1
	_use_word()
	events.append(["over", -1, 0])

# ---------- boats against boats ----------

func _bumps() -> void:
	for i in boats.size():
		var a: Boat = boats[i]
		if a.out or a.gone or a.crash_t > 0.0 or a.safe_t > 0.0:
			continue
		for j in range(i + 1, boats.size()):
			var b: Boat = boats[j]
			if b.out or b.gone or b.crash_t > 0.0 or b.safe_t > 0.0 or absf(a.y - b.y) > 1.2 or (a.remote and b.remote):
				continue
			if absf(a.pos.x - b.pos.x) > 7.0 or absf(a.pos.y - b.pos.y) > 7.0:
				continue
			var fa := a.fwd() * APART
			var fb := b.fwd() * APART
			var both: float = R[a.type] + R[b.type]
			var gap := Vector2.ZERO
			var far := INF
			for pa in [a.pos + fa, a.pos, a.pos - fa]:
				for pb in [b.pos + fb, b.pos, b.pos - fb]:
					var g_: Vector2 = pb - pa
					if g_.length_squared() < far:
						far = g_.length_squared()
						gap = g_
			far = sqrt(far)
			if far >= both or far < 0.001:
				continue
			var nrm := gap / far
			var push := (both - far) * 0.5
			var rel := (a.vel - b.vel).dot(nrm)
			if not a.remote:
				a.pos -= nrm * push * (2.0 if b.remote else 1.0)
				if rel > 0.0:
					a.vel -= nrm * rel * 0.6
			if not b.remote:
				b.pos += nrm * push * (2.0 if a.remote else 1.0)
				if rel > 0.0:
					b.vel += nrm * rel * 0.6
			if rel > 4.0:
				events.append(["bump", a.id, b.id])
				for k in [a, b]:
					if not k.remote:
						k.stun_t = 0.3

# ---------- the computer's drivers ----------

## Nobody runs away with it: those far ahead of the people ease off a little, those far behind find some more.
func _band(b: Boat) -> float:
	var best := -INF
	for o in boats:
		if o.id < people_n and not o.out:
			best = maxf(best, o.prog)
	if best == -INF or rule == "free":
		return b.skill
	var gap := (b.prog - best) * float(track.step)
	return b.skill * (1.0 - clampf(gap / 160.0, -0.045, 0.075))

func _think(b: Boat, dt: float) -> void:
	var n: int = track.n
	b.off_t -= dt
	if b.off_t <= 0.0:
		b.off_t = rng.randf_range(2.0, 5.0)
		b.off_to = rng.randf_range(-2.2, 2.2)
	b.off = move_toward(b.off, b.off_to, dt * 0.9)
	var look := 8.0 + b.f * 0.52
	var ti := posmod(int(b.s + look / float(track.step)), n)
	b.think_t -= dt
	if b.think_t <= 0.0:                # it looks up a dozen times a second
		b.think_t = 0.08
		b.want_d = _aim(b, ti)
	var c: Vector3 = track.pos[ti]
	var goal: Vector2 = Vector2(c.x, c.z) + (track.right[ti] as Vector2) * b.want_d
	# it is still sliding: steer for where it goes, not for where it points
	var turn := wrapf((goal - b.pos).angle() - b.a, -PI, PI)
	var slip := wrapf(b.vel.angle() - b.a, -PI, PI) if b.f > 6.0 else 0.0
	b.in_steer = clampf((turn - slip * 0.25) * 3.6, -1.0, 1.0)
	var dare: float = vmax[(b.idx + 4) % n] * (0.93 + 0.07 * b.skill) * lerpf(1.0, float(TYPES[b.type].turn), 0.5)
	var home: bool = track.way and (b.finished or b.again_t > 0.0)
	if home:                          # past the finish of a river: run out and stop before the end, each on its side
		dare = minf(dare, sqrt(2.0 * 6.0 * maxf(float(track.end) - 26.0 - b.id * 7.0 - b.s, 0.0)))
	b.in_gas = b.f < dare
	b.in_brake = b.f > dare + 2.4 and not b.air
	b.in_lean = 0.0
	if not b.air and b.chop + Tracks.val(track, b.s, 4) * 0.3 > 0.4:
		b.in_lean = 0.6                # nose down through the waves
	elif not b.air and absf(b.in_steer) < 0.25 and b.skill > 0.9:
		b.in_lean = -0.6               # and up on the flat
	var straight: bool = vmax[(b.idx + 36) % n] > b.top * 1.02 and vmax[(b.idx + 10) % n] > b.top * 1.08
	b.in_boost = not b.finished and b.boost > (0.0 if b.boosting else 0.45) and straight and not b.air and (b.place > 1 or b.boost > 0.9)
	b.in_trick = false
	if b.air:
		if b.trick < 0 and b.done_tricks.is_empty() and b.air_t > 0.1 and b.air_t < 0.35:
			var left := time_to_water(b)
			if rng.randf() < b.nerve * dt * 9.0:
				var pick := -1
				if left > 1.7 and rng.randf() < 0.3:
					pick = [DOUBLE, CORK][rng.randi() % 2]
				elif left > 1.18:
					pick = [ROLL, ROLL, BACKFLIP, FRONTFLIP, SPIN][rng.randi() % 5]
				elif left > 0.66:
					pick = WING
				if pick >= 0:
					b.trick_dir = 1.0 if rng.randf() < 0.5 else -1.0
					_start_trick(b, pick)
	elif absf(turn) > 0.42 and b.f > 13.0 and b.ramp < 0:
		b.in_trick = true            # late for the bend: swing the stern round
	# stuck against something: be put back
	b.stuck_t = b.stuck_t + dt if not home and b.f < 2.0 and t > 3.0 and b.crash_t <= 0.0 and b.stall_t <= 0.0 else 0.0
	if b.stuck_t > 1.8:
		b.stuck_t = 0.0
		_back(b)

## Where across the course it wants to be at sample ti.
func _aim(b: Boat, ti: int) -> float:
	var n: int = track.n
	var room: float = float(track.hw[ti]) - 1.3
	var want := clampf(line[ti] + b.off * (0.5 if absf(track.curv[ti]) > 0.015 else 1.0), -room, room)
	# go round whoever is right in front
	for o in boats:
		if o.id == b.id or o.out or o.gone:
			continue
		var ahead: float = o.prog - b.prog
		if ahead > 1.0 and ahead < 13.0 and absf(o.d - b.d) < 2.8 and b.f > o.f - 1.0:
			want += 3.0 * (1.0 if o.d < 0.0 or (absf(o.d) < 0.5 and b.id % 2 == 0) else -1.0)
	for k in track.ramps.size():         # a ramp: over it (the bold ones) or well clear of it, never half and half
		var r: Dictionary = track.ramps[k]
		var ahead := posmod(int(r.i) - b.idx, n)
		if ahead < 78 or posmod(b.idx - int(r.i), n) < 14:
			if fposmod(b.nerve * 7.0 + b.lap * 0.37 + k * 0.29, 1.0) < b.nerve and rule != "free" and not b.finished:
				want = float(r.d)
			elif absf(want - float(r.d)) < float(r.w) + 2.0:
				var hw: float = track.hw[r.i]
				want = float(r.d) + (float(r.w) + 2.3) * (1.0 if hw - float(r.d) > hw + float(r.d) else -1.0)
	for r in track.rocks:                # and never into a rock, wherever the others push it
		var ahead := posmod(int(r.i) - b.idx, n)
		if ahead < 46 and absf(want - float(r.d)) < float(r.r) + 1.9 and r.kind != Tracks.BUOY:
			want = float(r.d) + (float(r.r) + 2.2) * (1.0 if line[r.i] > float(r.d) else -1.0)
	return clampf(want, -room, room)

# ---------- online (2 to 4 people; each phone drives its own, the host also the computer's) ----------

func net_setup(p_owned: Array) -> void:
	net = true
	owned = p_owned
	ko_judge = 0 in owned
	for b in boats:
		b.remote = not (b.id in owned)
		b.n_pos = b.pos
		b.n_y = b.y

func net_pack() -> Array:
	var out: Array = []
	for id in owned:
		var b: Boat = boats[id]
		var bits := (1 if b.air else 0) | (2 if b.crash_t > 0.0 else 0) | (4 if b.boosting else 0) | (8 if b.finished else 0) | (32 if b.in_gas else 0)
		out.append([id, snappedf(b.pos.x, 0.01), snappedf(b.pos.y, 0.01), snappedf(b.y, 0.01), snappedf(wrapf(b.a, -PI, PI), 0.001), snappedf(b.vel.x, 0.01), snappedf(b.vel.y, 0.01),
			snappedf(b.vy, 0.01), snappedf(b.pitch, 0.01), b.lap, bits, b.trick, snappedf(b.trick_t, 0.01), b.laps_done.size(), snappedf(b.finish_time, 0.001), snappedf(b.slide * b.slide_dir, 0.01), snappedf(b.in_steer, 0.01), snappedf(b.trick_dir, 1.0), snappedf(b.lap_t0, 0.001), b.check, snappedf(b.check_t, 0.001)])
	return out

func net_apply(list: Array) -> void:
	for m in list:
		if not m is Array or m.size() < 18:
			continue
		var id := int(m[0])
		if id < 0 or id >= boats.size() or id in owned:
			continue
		var b: Boat = boats[id]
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

func _remote(b: Boat, dt: float) -> void:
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
	b.rough = absf(b.d) > float(track.hw[b.idx]) + 0.4 and not track.walls
	b.chop = Tracks.val(track, b.s, 1)
	if b.air:
		b.sea_y = water(b.pos.x, b.pos.y, b.s)
		b.vy -= G_AIR * dt
		b.y = maxf(b.sea_y, lerpf(b.y + b.vy * dt, maxf(b.sea_y, b.n_y + b.vy * ahead), 1.0 - exp(-5.0 * dt)))
	else:                              # the same waves run on this phone: it floats by itself
		b.ramp = -1
		_float(b, dt)
		b.air = false

## The host is gone: this phone drives the computer's boats on. / It is back: it takes them again.
func adopt(from_id: int) -> void:
	for i in range(from_id, boats.size()):
		if not (i in owned):
			owned.append(i)
		boats[i].remote = false
	ko_judge = true

func release(from_id: int) -> void:
	for i in range(from_id, boats.size()):
		owned.erase(i)
		boats[i].remote = true
	ko_judge = 0 in owned

## The word: the order everybody came in, for all phones the same. Each phone's own idea of it can differ (a finish
## still on its way, the computer's boats still out there), so the phone that judges writes it down when its race ends,
## and every phone that has it sends it on with each message: one that got lost does no harm.
## [seat whose phone wrote it, ids with the winner first, their times (-1 = out; none from a phone with an older game)]
var word: Array = []

func net_word(seat: int) -> Array:
	if word.is_empty() and done and ko_judge:
		var ids := results()
		var times := ids.map(func(id): return snappedf(final_time(boats[id]), 0.001))
		word = [seat, ids, times]
	return word

## Another phone's word. The first one stands; should two phones have written one, the lower seat's. True = it is new.
func net_hear(w: Array) -> bool:
	if w.size() < 3 or not (w[1] is Array) or not (w[2] is Array) or w[1].size() != boats.size():
		return false
	var ids: Array = w[1].map(func(x): return int(x))
	for b in boats:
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
			boats[word[1][i]].place = i + 1

func net_leave(id: int) -> void:
	if id >= 0 and id < boats.size() and not boats[id].gone and not boats[id].finished:
		boats[id].gone = true
		events.append(["left", id, 0])

# ---------- kept and taken up again (a cup, in the middle of a race) ----------

const KEEP := ["a", "s", "d", "lap", "prog", "boost", "check", "check_t", "lap_t0", "laps_done", "best_lap", "finished", "finish_time", "out", "place", "tricks_n", "trick_pts", "crashes", "best_air", "f", "skill", "nerve", "type"]

## Metres still to ride on a one-way course.
func to_go(b) -> float:
	if b.finished or b.again_t > 0.0:
		return 0.0
	return clampf(float(track.fin) - (b.s if b.s < float(track.end) else b.s - float(track.n)), 0.0, float(track.n)) * float(track.step)

func snapshot() -> Dictionary:
	var list: Array = []
	for b in boats:
		var one := {}
		for k in KEEP:
			one[k] = b.get(k)
		list.append(one)
	return {"t": t, "boats": list, "finish_count": finish_count, "out_count": out_count, "laps": laps, "rule": rule, "holeshot": holeshot, "geo": Tracks.GEO}

func restore(d: Dictionary) -> bool:
	var list = d.get("boats")
	if not list is Array or list.size() != boats.size() or str(d.get("rule", "")) != rule or int(d.get("laps", 0)) != laps or int(d.get("geo", 1)) != Tracks.GEO:
		return false
	t = float(d.t)
	finish_count = int(d.get("finish_count", 0))
	out_count = int(d.get("out_count", 0))
	holeshot = int(d.get("holeshot", -1))
	for i in boats.size():
		var b: Boat = boats[i]
		var one: Dictionary = list[i]
		_put(b, float(one.s), float(one.d))
		for k in KEEP:
			if one.has(k) and k not in ["s", "d"]:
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

func revs_of(b: Boat) -> float:
	if t < 0.0:
		return b.rev
	if b.air or b.crash_t > 0.0:                  # the propeller out of the water: it screams
		return 0.97 if b.in_gas else 0.55
	return clampf(0.22 + 0.68 * absf(b.f) / b.top + (0.06 if b.boosting else 0.0) + (0.05 if b.in_gas else -0.08), 0.0, 1.0)

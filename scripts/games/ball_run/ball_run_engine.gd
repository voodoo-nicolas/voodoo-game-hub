extends RefCounted

## Ball Run (rework, owner 2026-12-02): a glowing ball rolls along an endless neon
## road that floats between the towers of a megacity. The road is properly 3D: it
## is built piece by piece (straights, banked curves, rises and dips, 360° twists,
## loops, ramps that launch the ball over a gap, plain gaps to jump). On it:
## hazards (blocks, saw blades that slide across, laser gates that blink, speed
## traps) and power-ups (boost pads, shield orbs, magnet orbs, gems = coins).
## Own rule kept from the first version (2026-11-30): colour gates. The ball
## carries a colour; a gate lets only its own colour through; a colour orb before
## the gate gives the ball that colour.
## Pure logic, no Nodes (Vector3/Transform3D maths only), headless-testable.
##
## Track space: s = metres along the road, x = across it (-1 left edge .. 1 right
## edge, HW metres each side), h = height above the road surface. The ball always
## stays on its road (gravity pulls it to the surface, also upside down in a loop).
## Each sample i (one per DS metres) holds a frame (position, forward, up) and a
## kind: SURF (road), GAP (no road), RAMP (road; leaving it into a gap launches).

const HW := 1.8              # half width of the road, metres
const DS := 1.0              # metres between samples
const BR := 0.34             # ball radius
# [2026-12-02] One Play mode (owner): starts slow, keeps getting faster.
# (Was START_SPEED 12.0, MAX_SPEED 30.0, ACCEL 0.16 with Easy/Normal/Hard multipliers.)
# [2026-12-12] Owner: "take it down a bit, make it a little easier": slower build-up and a
# lower top speed. (Was START_SPEED 9.0, MAX_SPEED 42.0, ACCEL 0.22, ACCEL_GROW 0.0004.)
const START_SPEED := 8.5
const MAX_SPEED := 34.0
const ACCEL := 0.17          # m/s gained per second at the start
const ACCEL_GROW := 0.00025  # and the gain grows with distance (m/s² per metre)
## Hazards (blocks, saws, lasers) never come closer than this many seconds apart at the
## speed you meet them (owner 2026-12-12: the Saw Works stretch had one every 0.2 s).
# [2026-12-12] Owner: "some traps are so close together that jumping one makes you hit the
# next": a jump lasts 2 * JUMP_V / GRAVITY = 0.73 s, so 0.75 s apart meant landing on the next
# one. Now a full jump plus time to react. Gaps in the road count as hazards too. (Was 0.75.)
const HAZARD_GAP_S := 1.1
const HELIX_PITCH := 0.16    # climb of a helix turn (64 m round: ~10 m up per turn)
const JUMP_V := 6.6
const RAMP_V := 8.4
const GRAVITY := 18.0
const AHEAD := 160.0         # road built this far ahead of the ball
const BEHIND := 40.0         # and kept this far behind (camera, trail)
const COLORS := 3
const SURF := 1
const GAP := 0
const RAMP := 2
const BOOST_T := 2.2
const SLOW_T := 1.6
const SHIELD_T := 8.0
## Health (owner 2026-12-05): a hit costs HIT_COST instead of ending the run; health
## comes back slowly after REGEN_WAIT seconds without a hit. Three hits close together
## (or a fall off the road) end the run.
const HP_MAX := 100.0
const HIT_COST := 30.0       # [2026-12-12] easier: four quick hits end a life (was 40.0: three)
const REGEN := 9.0           # health per second
const REGEN_WAIT := 1.5
const MAGNET_T := 10.0
## Districts (owner 2026-12-04: "a variety of levels"): every ZONE_LEN metres the road
## changes character -- which pieces it is made of, and what stands on it.
const ZONE_LEN := 500.0
# [2026-12-12] Owner: "the loops and twirls are great, add more": every district now also
# has corkscrews (a twist while curving), double twists, double loops and spiral helixes,
# and a seventh district, Twister Heights, is mostly those. (Old bags: loop 4/16/2/3/3/3,
# twist 5/16/2/3/4/3, no new pieces.)
# [2026-12-12] Owner: "make turns/curves/bends in the track that also turn the screen": two
# new pieces in every district, "bend" (a hard, steeply banked turn) and "sbend" (left-right
# banked chicane); plain curves bank more too (BANK, was 0.3). The camera rides the road's
# own frame, so a banked road tilts the whole view.
# [2026-12-12] Owner: "make more levels: one at street level, one at street level going in
# and out of tunnels / subway tunnels / sewers; one long track, with checkpoints that mark a
# new level". Districts are the levels now (level() counts them, the arch at each boundary
# says LEVEL n). Two new ones: "street" = the road lies on the ground (flat pieces only, no
# bank, ground height per sample in `gys`); "under" = stretches of it run through subway
# and sewer tunnels (`tubes`: 1 subway, 2 sewer).
# [2026-12-30] Owner: "ball run can also have other levels... not just the neon city: a beach
# level, a mountain level, etc.": seven places outside the city stand between the nine city
# levels ("place" = which one; ball_run_places.gd draws it). The arch into such a level is a
# portal. "flat" = no hills or twists: the road runs low over the water (it may still bank).
# In a flying place the road stays near the height it came in at (LOW_ROOM), so the ground of
# that place can lie at one height below it.
const ZONES := [
	{"name": "Neon Boulevard", "bag": {"straight": 22, "curve": 26, "bend": 12, "sbend": 8, "hill": 20, "gap": 8, "jump": 6, "twist": 7, "loop": 6, "cork": 4, "twist2": 2, "loop2": 1, "helix": 3}, "deco": ""},
	{"name": "Sunny Beach", "place": "beach", "flat": true, "bag": {"straight": 18, "curve": 28, "bend": 14, "sbend": 16, "gap": 10, "jump": 12, "loop": 8, "loop2": 2}, "deco": "gem"},
	{"name": "Loop Alley", "bag": {"straight": 14, "curve": 16, "bend": 8, "sbend": 6, "hill": 10, "gap": 4, "jump": 4, "twist": 16, "loop": 18, "cork": 8, "twist2": 6, "loop2": 8, "helix": 6}, "deco": "gem"},
	{"name": "Snowy Peaks", "place": "snow", "bag": {"straight": 14, "curve": 22, "bend": 14, "sbend": 10, "hill": 30, "gap": 6, "jump": 12, "twist": 4, "loop": 4, "cork": 4, "twist2": 2, "loop2": 2, "helix": 8}, "deco": "boost"},
	{"name": "Downtown Streets", "street": true, "bag": {"straight": 24, "curve": 26, "bend": 12, "sbend": 12, "gap": 8, "jump": 10, "loop": 8, "loop2": 2}, "deco": "block"},
	{"name": "Jungle Ruins", "place": "jungle", "bag": {"straight": 18, "curve": 28, "bend": 14, "sbend": 14, "hill": 16, "gap": 12, "jump": 8, "twist": 6, "loop": 6, "cork": 4, "twist2": 1, "loop2": 1, "helix": 4}, "deco": "block"},
	{"name": "Saw Works", "bag": {"straight": 30, "curve": 18, "bend": 8, "sbend": 6, "hill": 12, "gap": 4, "jump": 2, "twist": 4, "loop": 4, "cork": 3, "twist2": 2, "loop2": 1, "helix": 2}, "deco": "saw"},
	{"name": "Red Canyon", "place": "canyon", "bag": {"straight": 18, "curve": 18, "bend": 12, "sbend": 10, "hill": 20, "gap": 14, "jump": 18, "twist": 4, "loop": 8, "cork": 4, "twist2": 1, "loop2": 3, "helix": 4}, "deco": "boost"},
	{"name": "Skyway", "bag": {"straight": 14, "curve": 14, "bend": 8, "sbend": 6, "hill": 26, "gap": 14, "jump": 14, "twist": 4, "loop": 4, "cork": 4, "twist2": 2, "loop2": 2, "helix": 8}, "deco": "boost"},
	{"name": "Coral Reef", "place": "reef", "bag": {"straight": 12, "curve": 20, "bend": 12, "sbend": 12, "hill": 14, "gap": 5, "jump": 5, "twist": 14, "loop": 8, "cork": 12, "twist2": 6, "loop2": 3, "helix": 8}, "deco": "gem"},
	{"name": "Underground", "street": true, "under": true, "bag": {"straight": 30, "curve": 26, "bend": 10, "sbend": 14, "gap": 8, "jump": 5, "loop": 5}, "deco": "laser"},
	{"name": "Lava Island", "place": "lava", "bag": {"straight": 24, "curve": 22, "bend": 12, "sbend": 10, "hill": 14, "gap": 12, "jump": 10, "twist": 4, "loop": 6, "cork": 4, "twist2": 2, "loop2": 2, "helix": 2}, "deco": "saw"},
	{"name": "Laser Grid", "bag": {"straight": 30, "curve": 22, "bend": 8, "sbend": 6, "hill": 10, "gap": 4, "jump": 3, "twist": 5, "loop": 4, "cork": 4, "twist2": 2, "loop2": 2, "helix": 2}, "deco": "laser"},
	{"name": "Block Maze", "bag": {"straight": 30, "curve": 26, "bend": 10, "sbend": 6, "hill": 12, "gap": 4, "jump": 3, "twist": 4, "loop": 4, "cork": 3, "twist2": 2, "loop2": 2, "helix": 2}, "deco": "block"},
	{"name": "Twister Heights", "bag": {"straight": 10, "curve": 10, "bend": 12, "sbend": 10, "hill": 8, "gap": 3, "jump": 3, "twist": 14, "loop": 14, "cork": 14, "twist2": 10, "loop2": 10, "helix": 12}, "deco": "gem"},
	{"name": "Outer Space", "place": "space", "bag": {"straight": 14, "curve": 16, "bend": 10, "sbend": 8, "hill": 12, "gap": 8, "jump": 10, "twist": 10, "loop": 12, "cork": 12, "twist2": 6, "loop2": 8, "helix": 8}, "deco": "laser"},
]
const LOW_ROOM := 2.0        # in a place (and shortly after it) hills lead up again below this depth
const AFTER_PLACE := 200.0   # metres into the next level that still show the last place round the road
## Pieces that are a show of their own: a short straight follows each, gems run through them.
const SPECIALS := ["loop", "twist", "jump", "gap", "cork", "twist2", "loop2", "helix"]
## Sideways lean of the road in a turn, radians: plain curve, hard bend.
const BANK := 0.45
const BANK_HARD := 0.85
## Pieces that get no support pillars (a pillar from the top of a loop dropped straight
## through it: owner 2026-12-12, "a wall goes through the loop").
const NO_PILLARS := ["loop", "loop2", "helix", "twist", "twist2", "cork"]
## First road distance each piece can turn up at (twists and loops come sooner than before:
## were 250 / 350 m).
const FIRST_AT := {"gap": 60.0, "jump": 150.0, "twist": 150.0, "cork": 200.0, "loop": 250.0, "helix": 300.0, "twist2": 400.0, "loop2": 600.0, "bend": 80.0, "sbend": 120.0}
## Checkpoints (owner 2026-12-12: "checkpoints to continue where you die"): every CP_LEN
## metres; after the last life the run can carry on from the last one passed.
const CP_LEN := 250.0
const NO_GROUND := -1.0e9    # `gys` value where the road flies (no street under it)
const TUBE_SUBWAY := 1
const TUBE_SEWER := 2
## Pieces that can run inside a tunnel (the rest need the open sky).
const TUBE_PIECES := ["straight", "curve", "bend", "sbend", "gap"]

var rng := RandomNumberGenerator.new()
var difficulty := 1          # 0 easy, 1 normal, 2 hard

# --- the road ---
var s0 := 0                  # global index of pts[0]
var pts: Array = []          # Vector3 per sample
var fwds: Array = []
var ups: Array = []
var kinds := PackedByteArray()
var tints := PackedByteArray()   # edge colour scheme per sample (0..2)
var bare := PackedByteArray()    # 1 = no support pillar under this sample (loops, helixes, twists)
var gys := PackedFloat32Array()  # street height under this sample (NO_GROUND = the road flies)
var tubes := PackedByteArray()   # 0 open air, TUBE_SUBWAY, TUBE_SEWER
var tube_kind := 0               # the tunnel being laid (Underground level)
var tube_left := 0               # pieces left of this tunnel / of this open stretch
var flat_zone := false           # the piece being shaped lies on the street: no bank
var g_pos := Vector3.ZERO
var g_fwd := Vector3(0, 0, -1)
var g_up := Vector3.UP
var g_tint := 0
var steps: Array = []        # queued {"yaw","pitch","roll","shift","kind"}
var pieces := 0
var last_piece := ""
var level_turns := false     # in and round a place: leaning curves turn at one height (a leaning turn sinks or climbs)
var zone_y := {}             # level number -> height the road comes into it at (its first piece)
var zone := 0                # the district the ball is in
var piece_marks: Array = []  # {"k", "s", "len"}: specials (loop/twist/jump) for the HUD

# --- the ball ---
var s := 8.0
var start_s := 8.0
var x := 0.0
var h := 0.0
var vh := 0.0
var base_speed := START_SPEED
var speed := START_SPEED
var dist := 0.0
var spin := 0.0              # roll angle, radians (the ball turns dist / BR)
var clock := 0.0
var gems := 0
var gates_passed := 0
var smashed := 0
var color := -1              # gate colour the ball carries (-1 none yet)
var boost_t := 0.0
var slow_t := 0.0
var shield_t := 0.0
var magnet_t := 0.0
var hp := HP_MAX
var hurt_t := 0.0            # seconds since the last hit (regen waits for REGEN_WAIT)
var over := false
var why := ""
var objects: Array = []      # {"id","k","s","x","w","h","amp","per","ph","col","hit"}
var next_id := 1
var last_haz := -1000.0      # road distance of the last hazard placed (HAZARD_GAP_S)
var calm_until := 40.0       # no hazards before this road distance (start, checkpoint restart)
var checkpoint := {}         # the last checkpoint passed: {"dist","base_speed","gems","gates","smashed"}
var cp_next := 0             # index of the next checkpoint arch to place on the road
# --- testing panel (F9 in the game; owner 2026-12-12) ---
var god := false             # nothing hurts, gaps carry the ball, any gate opens
var cheated := false         # the panel was used this run: no records, no stats
var force_piece := ""        # the next piece built is this one

## A new run; `from` > 0 starts it at that road distance (a checkpoint restart).
func reset(seed: int = 0, diff: int = 1, from: float = 0.0) -> void:
	rng.seed = seed if seed != 0 else randi()
	difficulty = clampi(diff, 0, 2)
	# s0 = 0
	s0 = int(floor(maxf(0.0, from) / DS))
	pts.clear()
	fwds.clear()
	ups.clear()
	kinds = PackedByteArray()
	tints = PackedByteArray()
	bare = PackedByteArray()
	gys = PackedFloat32Array()
	tubes = PackedByteArray()
	tube_kind = 0
	tube_left = 0
	flat_zone = false
	g_pos = Vector3.ZERO
	g_fwd = Vector3(0, 0, -1)
	g_up = Vector3.UP
	g_tint = 0
	steps.clear()
	pieces = 0
	last_piece = ""
	piece_marks.clear()
	zone_y.clear()
	zone = 0
	objects.clear()
	next_id = 1
	last_haz = -1000.0
	calm_until = 40.0
	checkpoint = {}
	cp_next = 1
	_add_sample(SURF)
	# s = 8.0
	# start_s = s
	start_s = 8.0
	s = start_s + float(s0) * DS
	x = 0.0
	h = 0.0
	vh = 0.0
	base_speed = START_SPEED  # (was * [0.85, 1.0, 1.12][difficulty])
	speed = base_speed
	# dist = 0.0
	dist = s - start_s
	spin = 0.0
	clock = 0.0
	gems = 0
	gates_passed = 0
	smashed = 0
	color = -1
	boost_t = 0.0
	slow_t = 0.0
	shield_t = 0.0
	magnet_t = 0.0
	over = false
	why = ""
	hp = HP_MAX
	hurt_t = 0.0
	cheated = god
	force_piece = ""
	if s0 > 0:
		calm_until = s + 40.0
		cp_next = int(floor(dist / CP_LEN + 0.001)) + 1
		zone = zone_at(dist)
	_extend()

## Carry on from the last checkpoint passed (after the last life): a fresh road from
## there, a little slower than you were going, with that point's score.
func resume(cp: Dictionary) -> void:
	reset(0, difficulty, float(cp.dist))
	base_speed = maxf(START_SPEED, float(cp.base_speed) * 0.85)
	speed = base_speed
	gems = int(cp.gems)
	gates_passed = int(cp.gates)
	smashed = int(cp.smashed)
	checkpoint = cp.duplicate()

## The district at road distance `at` (metres from the start).
static func zone_at(at: float) -> int:
	return int(maxf(0.0, at) / ZONE_LEN) % ZONES.size()

## The level number at road distance `at`: 1, 2, 3... (the districts come round again after the last).
static func level_at(at: float) -> int:
	return int(maxf(0.0, at) / ZONE_LEN) + 1

func level() -> int:
	return level_at(dist)

## The place outside the city a level is in ("" = the city).
static func place_at(at: float) -> String:
	return str(ZONES[zone_at(at)].get("place", ""))

func zone_name() -> String:
	return str(ZONES[zone].name)

func score() -> int:
	return int(dist) + gems * 10 + gates_passed * 25 + smashed * 15

## The base speed the ball has reached by road distance `d` (no boosts): v² = v0² + 2·a·d + g·d².
static func speed_at(d: float) -> float:
	return minf(MAX_SPEED, sqrt(START_SPEED * START_SPEED + 2.0 * ACCEL * d + ACCEL_GROW * d * d))

func on_ground() -> bool:
	return h <= 0.001 and vh <= 0.0 and kind_at(s) != GAP

func jump() -> bool:
	if over or not on_ground():
		return false
	vh = JUMP_V
	return true

func steer(to_x: float) -> void:
	x = clampf(to_x, -1.0 + BR / HW, 1.0 - BR / HW)

# ---------- road geometry ----------

func kind_at(at: float) -> int:
	var i := int(floor(at / DS)) - s0
	if i < 0 or i >= kinds.size():
		return SURF
	return kinds[i]

## Frame at distance `at`: basis x = right, y = up, z = back (-forward).
func xform(at: float) -> Transform3D:
	var f := at / DS - float(s0)
	var n := pts.size()
	if n == 0:
		return Transform3D.IDENTITY
	var i := clampi(int(floor(f)), 0, n - 1)
	var j := mini(i + 1, n - 1)
	var t := clampf(f - float(i), 0.0, 1.0)
	if f < 0.0:
		t = 0.0
	var p: Vector3 = (pts[i] as Vector3).lerp(pts[j], t)
	var fw: Vector3 = (fwds[i] as Vector3).lerp(fwds[j], t).normalized()
	var up: Vector3 = (ups[i] as Vector3).lerp(ups[j], t)
	up = (up - fw * up.dot(fw)).normalized()
	var right := fw.cross(up)
	return Transform3D(Basis(right, up, -fw), p)

func point(at: float, xn: float, hh: float) -> Vector3:
	var t := xform(at)
	return t.origin + t.basis.x * (xn * HW) + t.basis.y * hh

func last_s() -> float:
	return float(s0 + pts.size() - 1) * DS

func _add_sample(k: int, no_pillar: bool = false, gy: float = NO_GROUND, tube: int = 0) -> void:
	pts.append(g_pos)
	fwds.append(g_fwd)
	ups.append(g_up)
	kinds.append(k)
	tints.append(g_tint)
	bare.append(1 if no_pillar else 0)
	gys.append(gy)
	tubes.append(tube)

func _extend() -> void:
	while last_s() < s + AHEAD:
		if steps.is_empty():
			_next_piece()
		var st: Dictionary = steps.pop_front()
		_apply(st)
		_add_sample(int(st.kind), bool(st.get("np", false)), float(st.get("gy", NO_GROUND)), int(st.get("tube", 0)))
	# Forget the road far behind (in batches: slicing arrays is not free).
	var behind := int(floor(s / DS)) - s0 - int(BEHIND / DS)
	if behind > 30:
		pts = pts.slice(behind)
		fwds = fwds.slice(behind)
		ups = ups.slice(behind)
		kinds = kinds.slice(behind)
		tints = tints.slice(behind)
		bare = bare.slice(behind)
		gys = gys.slice(behind)
		tubes = tubes.slice(behind)
		s0 += behind

func _apply(st: Dictionary) -> void:
	var right := g_fwd.cross(g_up)
	if st.yaw != 0.0:
		g_fwd = g_fwd.rotated(g_up, st.yaw)
	if st.pitch != 0.0:
		g_fwd = g_fwd.rotated(right, st.pitch)
		g_up = g_up.rotated(right, st.pitch)
	if st.roll != 0.0:
		g_up = g_up.rotated(g_fwd, st.roll)
	if float(st.get("wyaw", 0.0)) != 0.0:
		# Turn round the world's vertical (a helix keeps its climb while it turns).
		g_fwd = g_fwd.rotated(Vector3.UP, st.wyaw)
		g_up = g_up.rotated(Vector3.UP, st.wyaw)
	g_fwd = g_fwd.normalized()
	g_up = (g_up - g_fwd * g_up.dot(g_fwd)).normalized()
	g_pos += g_fwd * DS + g_fwd.cross(g_up) * float(st.shift)
	if st.get("end", false):
		# Every piece ends level: snap away the rounding drift.
		var flat := Vector3(g_fwd.x, 0.0, g_fwd.z)
		if flat.length() > 0.5:
			g_fwd = flat.normalized()
			g_up = Vector3.UP

static func _ease(t: float) -> float:
	return t - sin(TAU * t) / TAU

## Queue n steps of a piece shaped by profile k (amount a); the last one is marked.
func _shape(k: String, n: int, a: float, kind: int = SURF, mark_end: bool = true, bank: float = BANK) -> void:
	if flat_zone:
		bank = 0.0   # on the street the road stays flat (a leaning curve climbs or sinks: it would cut into the ground)
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var st := {"yaw": 0.0, "pitch": 0.0, "roll": 0.0, "shift": 0.0, "kind": kind, "end": false, "wyaw": 0.0}
		match k:
			"curve":
				if level_turns:
					st.wyaw = a * (_ease(t1) - _ease(t0))
				else:
					st.yaw = a * (_ease(t1) - _ease(t0))
				# st.roll = -0.3 * signf(a) * ...
				st.roll = -bank * signf(a) * (sin(PI * t1) - sin(PI * t0))   # banked into the curve
			"rise":
				st.pitch = a * (sin(PI * t1) - sin(PI * t0))
			"bump":
				st.pitch = a * (sin(TAU * t1) - sin(TAU * t0))
			"twist":
				st.roll = a * (_ease(t1) - _ease(t0))
			"loop":
				st.pitch = TAU * (t1 - t0)
				st.shift = a * (_ease(t1) - _ease(t0))
			"pitch":
				st.pitch = a / n
			"cork":
				st.wyaw = a * (_ease(t1) - _ease(t0))   # round the world's vertical: the heading turns by exactly a
				st.roll = signf(a) * TAU * (_ease(t1) - _ease(t0))
			"helix":
				st.wyaw = a * (t1 - t0)
		steps.append(st)
	if mark_end and not steps.is_empty():
		steps[-1]["end"] = true

## The next piece of road and what stands on it. Gets busier with distance.
func _next_piece() -> void:
	var gs := s0 + pts.size()            # global index of this piece's first sample
	var d := float(gs) * DS
	# var special := last_piece in ["loop", "twist", "jump", "gap"]
	var special := last_piece in SPECIALS
	g_tint = rng.randi() % 3 if pieces > 0 else 0
	pieces += 1
	var k := "straight"
	if force_piece != "":
		k = force_piece
		force_piece = ""
	elif pieces > 2 and not special:
		# var bag := [["straight", 22.0], ["curve", 26.0], ["hill", 20.0]]
		# if d > 60.0: bag.append(["gap", 10.0])  ... (one mix for the whole run; now per district)
		var zw: Dictionary = ZONES[zone_at(d)].bag
		# var bag := [["straight", float(zw.straight)], ["curve", float(zw.curve)], ["hill", float(zw.hill)]]
		var bag := [["straight", float(zw.straight)], ["curve", float(zw.curve)], ["hill", float(zw.get("hill", 0.0))]]
		# if d > 60.0: bag.append(["gap", ...]) ... if d > 350.0: bag.append(["loop", ...])
		for pk in FIRST_AT:
			if d > float(FIRST_AT[pk]) and zw.has(pk):
				bag.append([pk, float(zw[pk])])
		var total := 0.0
		for b in bag:
			total += float(b[1])
		var r := rng.randf() * total
		for b in bag:
			r -= float(b[1])
			if r <= 0.0:
				k = b[0]
				break
	var n := 0
	var q0 := steps.size()
	var zd: Dictionary = ZONES[zone_at(d)]
	var lv := level_at(d)
	if not zone_y.has(lv):
		zone_y[lv] = g_pos.y
		zone_y.erase(lv - 3)
	# The road must not dive into the ground of a place it is in, or has only just left.
	var keep_up := -1.0e9
	if zd.has("place"):
		keep_up = float(zone_y[lv])
	elif lv > 1 and zone_y.has(lv - 1) and place_at(d - ZONE_LEN) != "" and fmod(d, ZONE_LEN) < AFTER_PLACE:
		keep_up = float(zone_y[lv]) + LOW_ROOM + 18.0   # only up, until that place is out of sight
	flat_zone = bool(zd.get("street", false))
	var level_road := flat_zone or bool(zd.get("flat", false))   # no hills, twists or drops
	if level_road and k in ["hill", "twist", "twist2", "cork", "helix"]:
		k = "curve"   # (a forced or left-over piece that needs the sky)
	var into_place := place_at(d + 90.0) != "" and not zd.has("place")   # the last pieces before a portal
	if into_place and k in ["hill", "helix"]:
		k = "curve"   # the road comes in at the height the place is built round
	level_turns = keep_up > -1.0e8 or into_place
	match k:
		"bend":
			# A hard, steeply banked turn: the whole view leans into it.
			n = rng.randi_range(22, 28)
			var hb := atan2(-g_fwd.x, -g_fwd.z)
			var ab := rng.randf_range(1.0, 1.35)
			var sb := 1.0 if rng.randf() < 0.5 else -1.0
			if absf(hb + sb * ab) > 1.2:
				sb = -sb
			if absf(hb + sb * ab) > 1.4:
				ab = maxf(0.5, 1.4 - absf(hb))   # near the limit both ways: a shorter turn back
				sb = -signf(hb)
			_shape("curve", n, sb * ab, SURF, true, BANK_HARD)
		"sbend":
			# A chicane: banked one way, then the other; the road ends up heading as before.
			var hs := atan2(-g_fwd.x, -g_fwd.z)
			var asb := rng.randf_range(0.7, 1.0)
			var ss := 1.0 if rng.randf() < 0.5 else -1.0
			if absf(hs + ss * asb) > 1.3:
				ss = -ss
			_shape("curve", 22, ss * asb, SURF, true, 0.7)
			_shape("curve", 22, -ss * asb, SURF, true, 0.7)
			n = 44
		"straight":
			# n = 16 if special else rng.randi_range(18, 32)
			# [2026-12-12] Longer run-out after a loop / twist / jump: its first metres are clear
			# (calm_until), hazards come only further on. (Was 16 m with a block right at the exit.)
			n = rng.randi_range(26, 34) if special else rng.randi_range(18, 32)
			_shape("straight", n, 0.0)
		"curve":
			n = rng.randi_range(28, 40)
			# Keep the road heading roughly one way so it never crosses itself.
			var heading := atan2(-g_fwd.x, -g_fwd.z)
			var amt := rng.randf_range(0.8, 1.4)
			var sgn := 1.0 if rng.randf() < 0.5 else -1.0
			if absf(heading + sgn * amt) > 1.2:
				sgn = -sgn
			_shape("curve", n, sgn * amt)
		"hill":
			n = rng.randi_range(30, 44)
			var a := rng.randf_range(0.25, 0.4)
			if rng.randf() < 0.4 and keep_up < -1.0e8:
				_shape("bump", n, a)
			else:
				var up := g_pos.y < -25.0 or (g_pos.y < 25.0 and rng.randf() < 0.5)
				if keep_up > -1.0e8:
					up = g_pos.y < keep_up - LOW_ROOM or (g_pos.y < keep_up + 20.0 and up)
				_shape("rise", n, a if up else -a)
		"twist":
			n = 40
			_shape("twist", n, TAU * (1.0 if rng.randf() < 0.5 else -1.0))
		"loop":
			n = 44
			_shape("loop", n, (2.0 * HW + 1.2) * (1.0 if rng.randf() < 0.5 else -1.0))
		"loop2":
			# Two loops back to back, each one stepping further sideways.
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			_shape("loop", 44, (2.0 * HW + 1.2) * side)
			_shape("loop", 44, (2.0 * HW + 1.2) * side)
			n = 88
		"cork":
			# A corkscrew: one full roll while the road sweeps round a curve.
			n = 52
			var heading2 := atan2(-g_fwd.x, -g_fwd.z)
			var amt2 := rng.randf_range(0.7, 1.1)
			var sg := 1.0 if rng.randf() < 0.5 else -1.0
			if absf(heading2 + sg * amt2) > 1.2:
				sg = -sg
			_shape("cork", n, sg * amt2)
		"twist2":
			n = 64
			_shape("twist", n, 2.0 * TAU * (1.0 if rng.randf() < 0.5 else -1.0))
		"helix":
			# A spiral: climb into one full turn round a tall axis and come out above where it
			# went in (the turns are HELIX_RISE apart, so the road never meets itself).
			var sh := 1.0 if rng.randf() < 0.5 else -1.0
			_shape("pitch", 6, HELIX_PITCH, SURF, false)
			_shape("helix", 64, TAU * sh, SURF, false)
			_shape("pitch", 6, -HELIX_PITCH)
			n = 76
		"gap":
			var g := clampi(3 + int(d / 250.0), 3, 6)
			_shape("straight", 6, 0.0)
			_shape("straight", g, 0.0, GAP)
			_shape("straight", 6, 0.0)
			n = 12 + g
		"jump":
			var g := clampi(4 + int(d / 250.0), 4, 7)   # was 5..10: the far side went out of view
			if level_road or level_turns:
				# On the street: up the ramp, over the trench, down onto level road at street
				# height again (the sky version lands a metre lower: it would dig into the ground).
				_shape("pitch", 8, 0.3, RAMP)
				_shape("pitch", g, -2.68 / float(g + 1), GAP)
				_shape("straight", 8, 0.0)
			else:
				_shape("pitch", 8, 0.3, RAMP)
				_shape("pitch", g, -0.6, GAP)
				_shape("pitch", 8, 0.3)
			n = 16 + g
	if k in NO_PILLARS:
		for qi in range(q0, steps.size()):
			steps[qi]["np"] = true
	if flat_zone:
		# The street lies at the height this piece starts at (every piece starts level).
		# Tunnels come in runs of 2-4 pieces, with 1-2 pieces of open street between.
		var tube := 0
		if bool(zd.get("under", false)):
			if tube_left <= 0:
				if tube_kind == 0:
					tube_kind = TUBE_SUBWAY if rng.randf() < 0.5 else TUBE_SEWER
					tube_left = rng.randi_range(2, 4)
				else:
					tube_kind = 0
					tube_left = rng.randi_range(1, 2)
			tube_left -= 1
			if k in TUBE_PIECES:
				tube = tube_kind
		for qi in range(q0, steps.size()):
			steps[qi]["gy"] = g_pos.y
			steps[qi]["tube"] = tube
	else:
		tube_kind = 0
		tube_left = 0
	flat_zone = false
	if k in ["gap", "jump"]:
		# A hole in the road is a hazard too: nothing to dodge just before it, and the
		# landing stays clear (owner 2026-12-12).
		var hole := d + (6.0 if k == "gap" else 8.0)
		_clear_hazards(hole - speed_at(hole) * HAZARD_GAP_S)
	if k in SPECIALS:
		# Owner 2026-12-12: "the first loop has a yellow block right after it. get rid of it":
		# the road after every loop, twist, jump... is clear for a good second.
		var out := d + float(n) * DS
		calm_until = maxf(calm_until, out + maxf(10.0, speed_at(out) * 0.6))
	last_piece = k
	# if k in ["loop", "twist", "jump", "gap"]:
	if k in SPECIALS:
		piece_marks.append({"k": k, "s": d, "len": float(n) * DS})
		if piece_marks.size() > 8:
			piece_marks.pop_front()
	_decorate(k, d, float(n) * DS)
	# Checkpoint arches on this stretch of road.
	while start_s + float(cp_next) * CP_LEN < d + float(n) * DS:
		var at := start_s + float(cp_next) * CP_LEN
		var o := {"id": next_id, "k": "cp", "s": at, "x": 0.0, "w": 0.0, "h": 0.0, "amp": 0.0, "per": 0.0, "ph": 0.0, "col": 0, "hit": false, "n": cp_next}
		next_id += 1
		var at_i := objects.bsearch_custom(at, func(a, b): return float(a.s) < float(b))
		objects.insert(at_i, o)
		cp_next += 1

## Take away the hazards from road distance `from` on (they stood too close to a gap).
func _clear_hazards(from: float) -> void:
	var i := objects.size() - 1
	while i >= 0 and float(objects[i].s) >= from - 20.0:
		if float(objects[i].s) >= from and str(objects[i].k) in ["block", "saw", "laser", "slow", "gate", "orb"]:
			objects.remove_at(i)
		i -= 1

func _add(o: Dictionary) -> Dictionary:
	o["id"] = next_id
	next_id += 1
	o["hit"] = false
	for key in ["x", "w", "h", "amp", "per", "ph"]:
		if not o.has(key):
			o[key] = 0.0
	if not o.has("col"):
		o["col"] = 0
	objects.append(o)
	return o

func _decorate(k: String, d: float, length: float) -> void:
	match k:
		# "loop", "twist":
		"loop", "twist", "cork", "twist2", "loop2", "helix", "sbend":
			var gx := rng.randf_range(-0.5, 0.5)
			var z := d + 4.0
			while z < d + length - 3.0:
				_add({"k": "gem", "s": z, "x": gx, "h": 0.5})
				z += 3.0
			return
		"gap":
			for i in 3:
				_add({"k": "gem", "s": d + 6.0 + float(i + 1), "x": 0.0, "h": 1.0})
			return
		"jump":
			for i in 3:
				_add({"k": "gem", "s": d + 8.0 + 2.0 + float(i) * 2.0, "x": 0.0, "h": 2.2})
			return
	# if d < 40.0:
	if d + length - 5.0 <= calm_until or d < 40.0:   # (was d < calm_until: a whole piece went quiet at speed)
		_gem_line(d + 10.0, 0.0, 4)
		return
	# var lvl := d / 400.0 + difficulty * 0.5
	var lvl := d / 500.0 + difficulty * 0.5   # [2026-12-12] easier: gets busy more slowly
	var z := d + rng.randf_range(5.0, 9.0)
	if z < calm_until and calm_until + 1.0 < d + length - 5.0:
		# The clear stretch after a stunt: gems lead through it, the first hazard may stand
		# right where it ends.
		_gem_line(z, rng.randf_range(-0.5, 0.5), 3)
		z = calm_until + 1.0
	var deco: String = ZONES[zone_at(d)].deco
	while z < d + length - 5.0:
		var r := rng.randf()
		# The district's own hazard or treat, a third of the time.
		if deco != "" and rng.randf() < 0.35:
			var dk := deco
			if dk in ["saw", "laser", "block"] and not _haz_ok(z):
				dk = "gem"   # too soon after the last hazard: a gem line instead
			match dk:
				"saw":
					# _add({"k": "saw", "s": z, "x": rng.randf_range(-0.3, 0.3), "amp": rng.randf_range(0.45, 0.75), ...
					_saw(z)
				"laser":
					_add({"k": "laser", "s": z, "per": 2.2, "ph": rng.randf() * 2.2})
				"block":
					_blocks(z, 2 + mini(1, int(lvl)))
				"boost":
					_add({"k": "boost", "s": z, "x": rng.randf_range(-0.6, 0.6)})
				_:
					_gem_line(z, rng.randf_range(-0.6, 0.6), rng.randi_range(4, 6))
			# z += rng.randf_range(9.0, 14.0) - minf(3.0, lvl)
			z += _space(z, lvl)
			continue
		# [2026-12-12] a shade fewer hazards (was 0.24 / 0.38 / 0.48).
		if r < 0.23 and _haz_ok(z):
			_blocks(z, 1 + mini(2, int(lvl)))
		elif r < 0.36 and d > 100.0 and _haz_ok(z):
			_saw(z)
		elif r < 0.46 and d > 200.0 and _haz_ok(z):
			_add({"k": "laser", "s": z, "per": 2.2, "ph": rng.randf() * 2.2})
		elif r < 0.56:
			_add({"k": "boost", "s": z, "x": rng.randf_range(-0.6, 0.6)})
		elif r < 0.63 and d > 150.0 and z >= calm_until:
			var tx := rng.randf_range(-0.6, 0.6)
			_add({"k": "slow", "s": z, "x": tx})
			_gem_line(z + 3.0, clampf(-tx, -0.6, 0.6), 2)
		elif r < 0.67:
			_add({"k": "shield", "s": z, "x": rng.randf_range(-0.6, 0.6), "h": 0.6})
		elif r < 0.70:
			_add({"k": "magnet", "s": z, "x": rng.randf_range(-0.6, 0.6), "h": 0.6})
		elif r < 0.80 and d > 400.0 and z + 18.0 < d + length - 2.0 and z + 16.0 - last_haz > speed_at(z) * HAZARD_GAP_S:
			var col := rng.randi() % COLORS
			_add({"k": "orb", "s": z, "x": rng.randf_range(-0.6, 0.6), "h": 0.5, "col": col})
			_add({"k": "gate", "s": z + 16.0, "col": col})
			last_haz = z + 16.0
			z += 16.0
		else:
			_gem_line(z, rng.randf_range(-0.6, 0.6), rng.randi_range(3, 5))
		# z += rng.randf_range(9.0, 14.0) - minf(3.0, lvl)
		z += _space(z, lvl)

## Room before the next thing on the road: shrinks with distance, but never less than
## HAZARD_GAP_S seconds at the speed the ball has by then.
func _space(z: float, lvl: float) -> float:
	return maxf(rng.randf_range(9.0, 14.0) - minf(3.0, lvl), speed_at(z) * HAZARD_GAP_S * 0.6)

## May a hazard stand at z? (Not within HAZARD_GAP_S seconds of the last one.) Claims the spot.
func _haz_ok(z: float) -> bool:
	if z < calm_until or z - last_haz < speed_at(z) * HAZARD_GAP_S:
		return false
	last_haz = z
	return true

## A saw blade sweeping one side of the road: the other side always stays open
## (was anywhere across, up to the whole width: owner 2026-12-12, "how do you pass it?").
func _saw(z: float) -> void:
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	_add({"k": "saw", "s": z, "x": side * rng.randf_range(0.3, 0.45), "amp": rng.randf_range(0.2, 0.35),
		"per": rng.randf_range(1.6, 2.8) / (1.0 + difficulty * 0.15), "ph": rng.randf() * TAU})

func _gem_line(z: float, gx: float, n: int) -> void:
	for i in n:
		_add({"k": "gem", "s": z + float(i) * 1.6, "x": gx, "h": 0.45})

## A row of blocks that always leaves a lane the ball fits through.
func _blocks(z: float, n: int) -> void:
	var placed: Array = []
	for i in n:
		var w := rng.randf_range(0.35, 0.65)
		var bx := rng.randf_range(-1.0 + w * 0.5, 1.0 - w * 0.5)
		var spans := placed.duplicate()
		spans.append([bx - w * 0.5, bx + w * 0.5])
		if widest_free(spans) >= 2.0 * (BR + 0.25) / HW:
			placed = spans
			_add({"k": "block", "s": z, "x": bx, "w": w})

## Widest free stretch across the road (normalized units) between spans [a, b].
static func widest_free(spans: Array) -> float:
	var sp := spans.duplicate()
	sp.sort_custom(func(a, b): return a[0] < b[0])
	var best := 0.0
	var edge := -1.0
	for p in sp:
		best = maxf(best, float(p[0]) - edge)
		edge = maxf(edge, float(p[1]))
	return maxf(best, 1.0 - edge)

func saw_x(o: Dictionary) -> float:
	return clampf(float(o.x) + float(o.amp) * sin(clock * TAU / float(o.per) + float(o.ph)), -0.8, 0.8)

func laser_on(o: Dictionary) -> bool:
	return fmod(clock + float(o.ph), float(o.per)) < float(o.per) * 0.55

# ---------- one step ----------

## Returns events: "gem", "orb", "gate", "boost", "slow", "shield", "magnet",
## "smash", "launch", "jump", "land", "crash", "fall", "zone", "hurt", "checkpoint".
func step(dt: float) -> Array:
	var ev: Array = []
	if over:
		return ev
	clock += dt
	boost_t = maxf(0.0, boost_t - dt)
	slow_t = maxf(0.0, slow_t - dt)
	shield_t = maxf(0.0, shield_t - dt)
	magnet_t = maxf(0.0, magnet_t - dt)
	hurt_t += dt
	if hurt_t > REGEN_WAIT:
		hp = minf(HP_MAX, hp + REGEN * dt)
	# var top: float = MAX_SPEED * [0.8, 1.0, 1.12][difficulty]
	# base_speed = minf(top, base_speed + ACCEL * dt * (1.0 + difficulty * 0.3))
	base_speed = minf(MAX_SPEED, base_speed + (ACCEL + dist * ACCEL_GROW) * dt)
	var want := base_speed * (1.45 if boost_t > 0.0 else 1.0) * (0.7 if slow_t > 0.0 else 1.0)
	speed = lerpf(speed, want, minf(1.0, dt * 4.0))
	var k0 := kind_at(s)
	var ds := speed * dt
	s += ds
	dist += ds
	spin += ds / BR
	var cpn := int(floor(dist / CP_LEN))
	if cpn >= 1 and cpn > int(checkpoint.get("n", 0)):
		checkpoint = {"n": cpn, "dist": float(cpn) * CP_LEN, "base_speed": base_speed, "gems": gems,
			"gates": gates_passed, "smashed": smashed}
		ev.append("checkpoint")
	_extend()
	var zn := zone_at(s - start_s)
	if zn != zone:
		zone = zn
		ev.append("zone")
	var k1 := kind_at(s)
	# var was_air := h > 0.001
	# (At a steady 60 fps a jump comes down to exactly 0 one frame early: no "land".)
	var was_air := h > 0.001 or vh < -1.0
	if k0 == RAMP and k1 == GAP and h <= 0.05:
		vh = RAMP_V
		ev.append("launch")
	vh -= GRAVITY * dt
	h += vh * dt
	if k1 != GAP or god:
		if h <= 0.0:
			if h < -0.5 and not god:
				# Came up out of a gap into the far side: that is a fall.
				_end("fall")
				ev.append("fall")
				return ev
			if was_air and vh < -2.0:
				ev.append("land")
			h = 0.0
			vh = 0.0
	elif h < -1.6:
		_end("fall")
		ev.append("fall")
		return ev
	for o in objects:
		if o.hit:
			continue
		var dz: float = float(o.s) - s
		if dz > 5.0:
			break
		match str(o.k):
			"gem":
				var near := absf(dz) < 0.8 and absf(float(o.x) - x) * HW < 0.6 and absf(h - float(o.h) + 0.3) < 1.0
				if near or (magnet_t > 0.0 and dz < 4.5 and dz > -0.5):
					o.hit = true
					gems += 1
					ev.append("gem")
			"block":
				if absf(dz) < 0.5 and absf(float(o.x) - x) < float(o.w) * 0.5 + BR / HW and h < 0.7:
					if not _hit(o, ev):
						return ev
			"saw":
				if absf(dz) < 0.45 and absf(saw_x(o) - x) * HW < 0.5 + BR and h < 0.85:
					if not _hit(o, ev):
						return ev
			"laser":
				if absf(dz) < 0.35 and h < 0.62 and laser_on(o):
					if not _hit(o, ev):
						return ev
			"boost":
				if absf(dz) < 0.8 and absf(float(o.x) - x) * HW < 0.8 and h < 0.3:
					o.hit = true
					boost_t = BOOST_T
					slow_t = 0.0
					ev.append("boost")
			"slow":
				if absf(dz) < 0.8 and absf(float(o.x) - x) * HW < 0.8 and h < 0.3 and boost_t <= 0.0:
					o.hit = true
					slow_t = SLOW_T
					ev.append("slow")
			"shield", "magnet":
				if absf(dz) < 0.8 and absf(float(o.x) - x) * HW < 0.7 and h < 1.4:
					o.hit = true
					if o.k == "shield":
						shield_t = SHIELD_T
					else:
						magnet_t = MAGNET_T
					ev.append(str(o.k))
			"orb":
				if absf(dz) < 0.8 and absf(float(o.x) - x) * HW < 0.7 and h < 1.4:
					o.hit = true
					color = int(o.col)
					ev.append("orb")
			"gate":
				if dz < 0.0:
					o.hit = true
					if int(o.col) != color:
						if not _hit(o, ev):
							return ev
					else:
						gates_passed += 1
						ev.append("gate")
	var keep_from := s - 12.0
	while not objects.is_empty() and float(objects[0].s) < keep_from:
		objects.pop_front()
	return ev

## A hazard was hit: a boost or a shield smashes through it; otherwise the run ends.
func _hit(o: Dictionary, ev: Array) -> bool:
	o.hit = true
	if god:
		return true
	if boost_t > 0.0 or shield_t > 0.0:
		if boost_t <= 0.0:
			shield_t = 0.0
		smashed += 1
		ev.append("smash")
		return true
	# was: _end("crash") on any hit
	hp -= HIT_COST
	hurt_t = 0.0
	if hp > 0.0:
		slow_t = maxf(slow_t, 0.6)   # a stumble
		ev.append("hurt")
		return true
	hp = 0.0
	_end("crash")
	ev.append("crash")
	return false

func _end(reason: String) -> void:
	over = true
	why = reason

## The 🛡 help: carry on after a crash or fall, on solid road past the trouble.
func revive() -> void:
	over = false
	hp = HP_MAX
	why = ""
	var at := s + 1.0
	while kind_at(at) == GAP or kind_at(at + 4.0) == GAP:
		at += 1.0
		if at > last_s() - 5.0:
			break
	s = at
	h = 0.0
	vh = JUMP_V * 0.6
	for o in objects:
		if float(o.s) < s + 10.0 and o.k != "gem":
			o.hit = true
	_extend()

# ---------- testing panel ----------

## Build `k` as the very next piece, a few metres ahead: the road past that point is
## thrown away and laid again. The world must drop its chunks (reset_road) afterwards.
func dev_piece(k: String) -> void:
	cheated = true
	var cut := int(floor(s / DS)) - s0 + 14
	# Not in the middle of a loop or twist: move the cut on to level road.
	while cut < pts.size() - 1 and ((ups[cut] as Vector3).y < 0.995 or kinds[cut] != SURF):
		cut += 1
	if cut >= pts.size() - 1:
		force_piece = k
		return
	pts = pts.slice(0, cut + 1)
	fwds = fwds.slice(0, cut + 1)
	ups = ups.slice(0, cut + 1)
	kinds = kinds.slice(0, cut + 1)
	tints = tints.slice(0, cut + 1)
	bare = bare.slice(0, cut + 1)
	gys = gys.slice(0, cut + 1)
	tubes = tubes.slice(0, cut + 1)
	g_pos = pts[cut]
	var flat := Vector3((fwds[cut] as Vector3).x, 0.0, (fwds[cut] as Vector3).z)
	g_fwd = flat.normalized() if flat.length() > 0.5 else (fwds[cut] as Vector3)
	g_up = Vector3.UP
	steps.clear()
	var cut_s := last_s()
	while not objects.is_empty() and float(objects[-1].s) > cut_s:
		objects.pop_back()
	cp_next = int(floor((cut_s - start_s) / CP_LEN + 0.001)) + 1
	last_piece = ""
	last_haz = cut_s
	force_piece = k
	_extend()

## Jump the run to road distance `to` (a fresh road from there, at the speed it has by then).
func dev_warp(to: float) -> void:
	var keep := [gems, gates_passed, smashed, difficulty]
	reset(0, difficulty, to)
	base_speed = speed_at(to)
	speed = base_speed
	gems = keep[0]
	gates_passed = keep[1]
	smashed = keep[2]
	cheated = true
